#pragma once
#include <QByteArray>
#include <QNetworkReply>
#include <functional>

namespace ClipboardHttpStream {
// Runs on the reply's owning thread. Validates headers and EOF before returning.
void receive(QNetworkReply* reply, quint64 offset, quint64 size, const QByteArray& etag,
             const std::function<void(const QByteArray&)>& sink,
             const std::function<bool()>& canceled, int inactivityTimeoutMs = 60000);
}
