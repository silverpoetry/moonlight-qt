// The source-side reverse transfer uses the actual NvHTTP implementation with
// a disposable test identity, never the user's pairing credentials.
#include "nvhttp.h"
#include "nvcomputer.h"
#include <QCoreApplication>
#include <QFile>
#include <QSslConfiguration>
#include <QSslKey>
#include <QElapsedTimer>
#include <QDebug>
#include <stdexcept>
#include <cstdio>

namespace { QSslConfiguration testIdentity; }
IdentityManager::IdentityManager() {}
IdentityManager* IdentityManager::get() { static IdentityManager instance; return &instance; }
QSslConfiguration IdentityManager::getSslConfig() { return testIdentity; }
QString IdentityManager::getUniqueId() { return QStringLiteral("fixture"); }
NvAddress NvComputer::preferredAddress() const { return NvAddress(); }

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    qInstallMessageHandler([](QtMsgType, const QMessageLogContext&, const QString& message) {
        fprintf(stderr, "%s\n", message.toUtf8().constData());
    });
    if (argc != 4) return 2;
    QFile certificateFile(QString::fromLocal8Bit(argv[2]));
    QFile keyFile(QString::fromLocal8Bit(argv[3]));
    if (!certificateFile.open(QIODevice::ReadOnly) || !keyFile.open(QIODevice::ReadOnly)) return 2;
    const QSslCertificate certificate(certificateFile.readAll());
    testIdentity = QSslConfiguration::defaultConfiguration();
    testIdentity.setLocalCertificate(certificate);
    testIdentity.setPrivateKey(QSslKey(keyFile.readAll(), QSsl::Rsa));
    const QString id = QStringLiteral("12345678-1234-1234-1234-123456789abc");
    try {
        NvHTTP http(NvAddress(QStringLiteral("127.0.0.1"), 1),
                    QString::fromLocal8Bit(argv[1]).toUShort(), certificate, true);
        QElapsedTimer timer;
        timer.start();
        for (int part = 0; part < 4; ++part) {
            QByteArray payload(1024 * 1024, Qt::Uninitialized);
            for (int i = 0; i < payload.size(); ++i) payload[i] = static_cast<char>((i + part) % 251);
            const QString requestId = QStringLiteral("22345678-1234-1234-1234-123456789ab%1").arg(part);
            http.fulfillClipboardFileRequest(id, requestId, NvHTTP::ClipboardFileRequestKind::Chunk, payload, 77);
        }
        const auto request = http.pollClipboardFileRequest(id, 77);
        if (request.found) throw std::runtime_error("Unexpected source request");
        qInfo() << "Windows reverse upload: 4 MiB sent through production NvHTTP in" << timer.elapsed() << "ms";
        return 0;
    } catch (const std::exception& error) {
        qCritical() << error.what();
        return 1;
    }
}
