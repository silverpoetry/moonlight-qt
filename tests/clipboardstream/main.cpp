#include "clipboardfilestream.h"
#include <QCoreApplication>
#include <cstdio>
#include <QDebug>
#include <atomic>
#include <chrono>
#include <stdexcept>

static void require(bool value, const char* message) {
    if (!value) { throw std::runtime_error(message); }
}

void testHttpStream();
#ifdef Q_OS_WIN
void testVirtualFiles();
#endif

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    qInstallMessageHandler([](QtMsgType, const QMessageLogContext&, const QString& message) {
        fprintf(stderr, "%s\n", message.toUtf8().constData());
    });
    try {
        testHttpStream();
#ifdef Q_OS_WIN
        testVirtualFiles();
#endif
        const quint64 size = 16 * 1024 * 1024 + 71;
        std::atomic<int> requests {0};
        std::atomic<quint64> produced {0};
        auto factory = [&]() -> ClipboardFileStream::Loader {
            return [&](quint64 offset, const ClipboardFileStream::Sink& sink, const ClipboardFileStream::Canceled& canceled) {
                ++requests;
                while (offset < size && !canceled()) {
                    int count = static_cast<int>(std::min<quint64>(128 * 1024, size - offset));
                    QByteArray bytes(count, Qt::Uninitialized);
                    for (int i = 0; i < count; ++i) { bytes[i] = static_cast<char>((offset + i) % 251); }
                    sink(bytes);
                    offset += static_cast<quint64>(count);
                    produced += static_cast<quint64>(count);
                }
            };
        };
        {
            ClipboardFileStream stream(size, factory, [] { return false; });
            for (quint64 offset = 0; offset < size;) {
                quint32 count = static_cast<quint32>(std::min<quint64>(65536, size - offset));
                auto data = stream.read(offset, count);
                for (int i = 0; i < data.size(); ++i) { require(static_cast<unsigned char>(data[i]) == (offset + i) % 251, "Data mismatch"); }
                offset += count;
            }
            require(requests == 1, "Small reads must share one continuous request");
            require(stream.read(3, 17).size() == 17, "Backward seek failed");
            require(requests == 2, "Seek must start one range response");
        }
        {
            ClipboardFileStream stream(size, factory, [] { return false; });
            stream.read(0, 1);
            const auto before = produced.load();
            std::this_thread::sleep_for(std::chrono::milliseconds(100));
            require(produced - before <= 2 * 1024 * 1024, "Producer exceeded buffer bound");
            // Destructor must wake a producer blocked on a full buffer.
        }
        {
            std::atomic<bool> canceled {false};
            ClipboardFileStream stream(size, factory, [&] { return canceled.load(); });
            stream.read(0, 1);
            canceled = true;
            bool rejected = false;
            try { stream.read(1, 1); } catch (...) { rejected = true; }
            require(rejected, "Generation cancellation returned stale bytes");
        }
        {
            ClipboardFileStream stream(5, []() -> ClipboardFileStream::Loader {
                return [](quint64, const ClipboardFileStream::Sink& sink, const ClipboardFileStream::Canceled&) { sink(QByteArray("bad")); };
            }, [] { return false; });
            bool rejected = false;
            try { stream.read(0, 5); } catch (...) { rejected = true; }
            require(rejected, "Truncated stream accepted");
        }
        {
            ClipboardFileStream stream(3, []() -> ClipboardFileStream::Loader {
                return [](quint64, const ClipboardFileStream::Sink& sink, const ClipboardFileStream::Canceled&) {
                    sink(QByteArray("abc"));
                    throw std::runtime_error("Failed final validation");
                };
            }, [] { return false; });
            bool rejected = false;
            try { stream.read(0, 3); } catch (...) { rejected = true; }
            require(rejected, "Last bytes exposed before successful EOF validation");
        }
        {
            ClipboardFileStream first(size, factory, [] { return false; });
            ClipboardFileStream clone(size, factory, [] { return false; });
            require(first.read(0, 17) == clone.read(0, 17), "Independent cloned streams differ");
            require(clone.read(size - 17, 17).size() == 17, "Clone seek failed");
            require(first.read(17, 17).size() == 17, "Clone disturbed original cursor");
        }
        qInfo() << "Clipboard stream tests passed: sequential, seek, bounded memory, cancel, truncation, final validation, clone";
        return 0;
    } catch (const std::exception& error) {
        qCritical() << error.what();
        return 1;
    }
}
