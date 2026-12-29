#pragma once

#include "identitymanager.h"
#include "nvapp.h"
#include "nvaddress.h"

#include <Limelight.h>

#include <QUrl>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>

#include <functional>

class NvComputer;

class NvDisplayMode
{
public:
    bool operator==(const NvDisplayMode& other) const
    {
        return width == other.width &&
                height == other.height &&
                refreshRate == other.refreshRate;
    }

    int width;
    int height;
    int refreshRate;
};
Q_DECLARE_TYPEINFO(NvDisplayMode, Q_PRIMITIVE_TYPE);

class GfeHttpResponseException : public std::exception
{
public:
    GfeHttpResponseException(int statusCode, QString message) :
        m_StatusCode(statusCode),
        m_StatusMessage(message.toUtf8())
    {

    }

    const char* what() const throw()
    {
        return m_StatusMessage.constData();
    }

    const char* getStatusMessage() const
    {
        return m_StatusMessage.constData();
    }

    int getStatusCode() const
    {
        return m_StatusCode;
    }

    QString toQString() const
    {
        return QString::fromUtf8(m_StatusMessage) + " (Error " + QString::number(m_StatusCode) + ")";
    }

private:
    int m_StatusCode;
    QByteArray m_StatusMessage;
};

class QtNetworkReplyException : public std::exception
{
public:
    QtNetworkReplyException(QNetworkReply::NetworkError error, QString errorText) :
        m_Error(error),
        m_ErrorText(errorText.toUtf8())
    {

    }

    const char* what() const throw()
    {
        return m_ErrorText.constData();
    }

    const char* getErrorText() const
    {
        return m_ErrorText.constData();
    }

    QNetworkReply::NetworkError getError() const
    {
        return m_Error;
    }

    QString toQString() const
    {
        return QString::fromUtf8(m_ErrorText) + " (Error " + QString::number(m_Error) + ")";
    }

private:
    QNetworkReply::NetworkError m_Error;
    QByteArray m_ErrorText;
};

class NvHTTP : public QObject
{
    Q_OBJECT

public:
    struct ClipboardBlobUploadResult {
        QString id;
        quint32 size;
        QByteArray sha256;
    };

    struct ClipboardFileOfferResult {
        QString id;
    };

    enum class ClipboardFileRequestKind {
        Manifest,
        Chunk,
    };

    struct ClipboardFileRequest {
        bool found;
        QString id;
        ClipboardFileRequestKind kind;
        quint32 fileIndex;
        quint64 offset;
        quint32 length;
    };

    enum NvLogLevel {
        NVLL_NONE,
        NVLL_ERROR,
        NVLL_VERBOSE
    };

    explicit NvHTTP(NvAddress address, uint16_t httpsPort, QSslCertificate serverCert, bool useTrueUid, QNetworkAccessManager* nam = nullptr);

    explicit NvHTTP(NvComputer* computer, QNetworkAccessManager* nam = nullptr);

    static
    int
    getCurrentGame(QString serverInfo);

    QString
    getServerInfo(NvLogLevel logLevel, bool fastFail = false);

    static
    void
    verifyResponseStatus(QString xml);

    static
    QString
    getXmlString(QString xml,
                 QString tagName);

    static
    QByteArray
    getXmlStringFromHex(QString xml,
                        QString tagName);

    QString
    openConnectionToString(QUrl baseUrl,
                           QString command,
                           QString arguments,
                           int timeoutMs,
                           NvLogLevel logLevel = NvLogLevel::NVLL_VERBOSE);

    void setServerCert(QSslCertificate serverCert);
    void setAddress(NvAddress address);
    void setHttpsPort(uint16_t port);
    void setTrueUid(bool useTrueUid);

    NvAddress address();

    QSslCertificate serverCert();

    uint16_t httpPort();

    uint16_t httpsPort();

    static
    QVector<int>
    parseQuad(QString quad);

    void
    quitApp();

    void
    startApp(QString verb,
             bool isGfe,
             int appId,
             PSTREAM_CONFIGURATION streamConfig,
             bool sops,
             bool localAudio,
             int gamepadMask,
             bool persistGameControllersOnDisconnect,
             QString& rtspSessionUrl);

    QVector<NvApp>
    getAppList();

    QImage
    getBoxArt(int appId);

    ClipboardBlobUploadResult
    uploadClipboardBlob(const QByteArray& mimeType,
                        const QByteArray& content,
                        quint64 originId);

    QByteArray
    downloadClipboardBlob(const QString& id,
                          const QByteArray& expectedMimeType,
                          quint64 requestOriginId,
                          quint32 expectedSize,
                          const QByteArray& expectedSha256);

    ClipboardFileOfferResult
    registerClipboardFileSource(quint64 originId);

    ClipboardFileRequest
    pollClipboardFileRequest(const QString& id,
                             quint64 originId,
                             const std::function<bool()>& cancelRequested = {});

    void
    fulfillClipboardFileRequest(const QString& id,
                                const QString& requestId,
                                ClipboardFileRequestKind kind,
                                const QByteArray& content,
                                quint64 originId);

    void
    rejectClipboardFileRequest(const QString& id,
                               const QString& requestId,
                               quint64 originId);

    void
    releaseClipboardFileSource(const QString& id,
                               quint64 originId);

    QByteArray
    downloadClipboardFileManifest(const QString& id,
                                  quint64 requestOriginId);

    // Must be called on the transport's owning worker. Never buffers a whole file.
    void streamClipboardFile(const QString& id, quint32 fileIndex, quint64 offset,
                             quint64 size, quint64 originId,
                             const std::function<void(const QByteArray&)>& sink,
                             const std::function<bool()>& canceled);

    static
    QVector<NvDisplayMode>
    getDisplayModeList(QString serverInfo);

    QUrl m_BaseUrlHttp;
    QUrl m_BaseUrlHttps;
private:
    QNetworkRequest
    createRequest(const QUrl& url);

    QNetworkReply*
    executeRequest(QNetworkRequest request,
                   const QByteArray* uploadData,
                   QString command,
                   int timeoutMs,
                   NvLogLevel logLevel,
                   qint64 maximumResponseBytes = 0,
                   bool reuseConnection = false,
                   const std::function<bool()>& cancelRequested = {});

    void
    handleSslErrors(QNetworkReply* reply, const QList<QSslError>& errors);

    QNetworkReply*
    openConnection(QUrl baseUrl,
                   QString command,
                   QString arguments,
                   int timeoutMs,
                   NvLogLevel logLevel);

    NvAddress m_Address;
    QNetworkAccessManager* m_Nam;
    QSslCertificate m_ServerCert;
    bool m_UseTrueUid;
};
