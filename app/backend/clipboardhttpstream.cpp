#include "clipboardhttpstream.h"
#include <QEventLoop>
#include <QElapsedTimer>
#include <QTimer>
#include <exception>
#include <stdexcept>

void ClipboardHttpStream::receive(QNetworkReply* reply, quint64 offset, quint64 size, const QByteArray& etag,
                                  const std::function<void(const QByteArray&)>& sink,
                                  const std::function<bool()>& canceled, int inactivityTimeoutMs)
{
    QEventLoop loop;
    QElapsedTimer idle;
    idle.start();
    quint64 received = 0;
    bool metadataChecked = false;
    std::exception_ptr failure;
    const auto drain = [&] {
        if (failure) { return; }
        try {
            if (canceled()) { throw std::runtime_error("File transfer canceled"); }
            if (!metadataChecked) {
                const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
                bool sizeOk = false, lengthOk = false;
                const quint64 responseSize = reply->rawHeader("X-Clipboard-File-Size").toULongLong(&sizeOk);
                const quint64 length = reply->rawHeader("Content-Length").toULongLong(&lengthOk);
                if (status != (offset == 0 ? 200 : 206) || !sizeOk || responseSize != size ||
                        !lengthOk || length != size - offset || reply->rawHeader("ETag") != etag ||
                        reply->rawHeader("Content-Type") != "application/octet-stream" ||
                        reply->hasRawHeader("Content-Encoding") ||
                        (offset != 0 && reply->rawHeader("Content-Range") !=
                         "bytes " + QByteArray::number(offset) + "-" + QByteArray::number(size - 1) + "/" + QByteArray::number(size))) {
                    throw std::runtime_error("File stream response metadata mismatch");
                }
                metadataChecked = true;
            }
            while (reply->bytesAvailable() > 0) {
                QByteArray bytes = reply->read(256 * 1024);
                if (bytes.isEmpty()) { break; }
                if (static_cast<quint64>(bytes.size()) > size - offset - received) {
                    throw std::runtime_error("Oversized file stream");
                }
                sink(bytes); // bounded backpressure; cancellation also wakes the sink
                received += static_cast<quint64>(bytes.size());
                idle.restart();
            }
        } catch (...) {
            failure = std::current_exception();
            if (reply->isRunning() && reply->error() == QNetworkReply::NoError) { reply->abort(); }
            loop.quit();
        }
    };
    QObject::connect(reply, &QNetworkReply::readyRead, &loop, drain);
    QObject::connect(reply, &QNetworkReply::finished, &loop, &QEventLoop::quit);
    QTimer timer;
    timer.setInterval(100);
    QObject::connect(&timer, &QTimer::timeout, &loop, [&] {
        if (canceled() || idle.elapsed() > inactivityTimeoutMs) {
            failure = std::make_exception_ptr(std::runtime_error(canceled() ? "File transfer canceled" : "File stream stalled"));
            if (reply->isRunning() && reply->error() == QNetworkReply::NoError) { reply->abort(); }
            loop.quit();
        }
    });
    timer.start();
    if (!reply->isFinished()) { loop.exec(); }
    if (!failure && reply->error() == QNetworkReply::NoError) { drain(); }
    if (failure) { std::rethrow_exception(failure); }
    if (reply->error() != QNetworkReply::NoError) {
        throw std::runtime_error(reply->errorString().toStdString());
    }
    if (!metadataChecked || received != size - offset) { throw std::runtime_error("Truncated file stream"); }
}
