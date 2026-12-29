#pragma once
#include "nvapp.h"
#include <QDateTime>
#include <QVector>

namespace RecentSession {
struct Entry {
    int appId = 0;
    QString appName;
    qint64 usedAt = 0;
};
inline QString key(const QString& uuid) { return "recentSessions/" + uuid + '/'; }
inline Entry read(const QString& uuid) {
    QSettings settings;
    const QString prefix = key(uuid);
    return {settings.value(prefix + "appId").toInt(), settings.value(prefix + "appName").toString(),
            settings.value(prefix + "usedAt").toLongLong()};
}
inline void record(const QString& uuid, const NvApp& app) {
    if (uuid.isEmpty() || app.id <= 0) return;
    QSettings settings;
    const QString prefix = key(uuid);
    settings.setValue(prefix + "appId", app.id);
    settings.setValue(prefix + "appName", app.name);
    settings.setValue(prefix + "usedAt", QDateTime::currentMSecsSinceEpoch());
}
// A running app must never be replaced implicitly. An explicit user-selected
// default takes precedence over history. Missing/hidden recent apps fall back to browsing.
inline NvApp preferred(const QVector<NvApp>& apps, int runningId, int recentId) {
    if (runningId > 0) {
        for (const auto& app : apps) if (app.id == runningId) return app;
        NvApp running;
        running.id = runningId;
        running.name = QStringLiteral("Application");
        return running;
    }
    for (const auto& app : apps) if (app.directLaunch && !app.hidden) return app;
    for (const auto& app : apps) if (app.id == recentId && !app.hidden) return app;
    return {};
}
}
