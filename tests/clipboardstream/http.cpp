#include "clipboardhttpstream.h"
#include <QNetworkAccessManager>
#include <QTcpServer>
#include <QTcpSocket>
#include <QElapsedTimer>
#include <QDebug>
#include <atomic>
#include <future>
#include <memory>
#include <thread>
#include <stdexcept>

namespace {
class HttpFixture {
public:
    std::atomic<bool> stop {false};
    std::thread worker;
    quint16 port;
    HttpFixture(QByteArray response, bool stall = false) {
        std::promise<quint16> ready;
        auto future = ready.get_future();
        worker = std::thread([this, response, stall, &ready] {
            QTcpServer server;
            if (!server.listen(QHostAddress::LocalHost)) { ready.set_value(0); return; }
            ready.set_value(server.serverPort());
            while (!stop && !server.hasPendingConnections()) { server.waitForNewConnection(50); }
            if (stop) { return; }
            std::unique_ptr<QTcpSocket> socket(server.nextPendingConnection());
            QByteArray request;
            QElapsedTimer timeout;
            timeout.start();
            while (!stop && !request.contains("\r\n\r\n") && timeout.elapsed() < 5000) {
                socket->waitForReadyRead(50);
                request += socket->readAll();
            }
            if (stall) {
                while (!stop) { std::this_thread::sleep_for(std::chrono::milliseconds(10)); }
                return;
            }
            // Deliberately fragment writes to exercise incremental draining.
            for (int position = 0; !stop && position < response.size(); position += 7919) {
                socket->write(response.constData() + position, qMin<qint64>(7919, response.size() - position));
                while (!stop && socket->bytesToWrite() && socket->waitForBytesWritten(1000)) { }
            }
            socket->disconnectFromHost();
        });
        port = future.get();
        if (!port) { stop = true; worker.join(); throw std::runtime_error("Cannot start HTTP fixture"); }
    }
    ~HttpFixture() { stop = true; worker.join(); }
};
}

void testHttpStream() {
    const QByteArray payload(2 * 1024 * 1024 + 13, 'x');
    const auto responseFor = [&](quint64 offset) {
        QByteArray headers = offset == 0 ? "HTTP/1.1 200 OK\r\n" : "HTTP/1.1 206 Partial Content\r\n";
        headers += "Content-Length: " + QByteArray::number(payload.size() - static_cast<qint64>(offset)) + "\r\n";
        headers += "X-Clipboard-File-Size: " + QByteArray::number(payload.size()) + "\r\n";
        headers += "ETag: \"test:0\"\r\nContent-Type: application/octet-stream\r\nConnection: close\r\n";
        if (offset) { headers += "Content-Range: bytes " + QByteArray::number(offset) + "-" + QByteArray::number(payload.size() - 1) + "/" + QByteArray::number(payload.size()) + "\r\n"; }
        return headers + "\r\n" + payload.mid(static_cast<int>(offset));
    };
    const auto run = [&](QByteArray response, quint64 offset, bool expectSuccess, bool stall = false, bool cancel = false) {
        HttpFixture fixture(response, stall);
        QNetworkAccessManager manager;
        std::unique_ptr<QNetworkReply> reply(manager.get(QNetworkRequest(QUrl("http://127.0.0.1:" + QString::number(fixture.port)))));
        reply->setReadBufferSize(1024 * 1024);
        QByteArray received;
        bool success = true;
        try {
            ClipboardHttpStream::receive(reply.get(), offset, payload.size(), "\"test:0\"",
                [&](const QByteArray& bytes) { received += bytes; }, [cancel] { return cancel; }, stall ? 200 : 5000);
        } catch (const std::exception& error) { success = false; if (expectSuccess) qCritical() << "HTTP test:" << error.what(); }
        if (success != expectSuccess || (success && received != payload.mid(static_cast<int>(offset)))) {
            throw std::runtime_error("HTTP stream validation test failed");
        }
    };
    run(responseFor(0), 0, true);
    run(responseFor(123), 123, true);
    run(responseFor(0).replace("\"test:0\"", "\"wrong\""), 0, false);
    run(responseFor(0).replace("application/octet-stream", "text/plain"), 0, false);
    run(responseFor(0).replace("ETag:", "Content-Encoding: gzip\r\nETag:"), 0, false);
    run(responseFor(123).replace("bytes 123-", "bytes 122-"), 123, false);
    auto shortBody = responseFor(0);
    shortBody.chop(7);
    run(shortBody, 0, false);
    run(responseFor(0), 0, false, true); // inactivity timeout
    run(responseFor(0), 0, false, true, true); // cancellation while waiting for headers
}
