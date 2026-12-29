#pragma once

#include <QList>
#include <QRect>
#include <QSettings>
#include <QSize>

namespace WindowGeometry {
inline QRect restore(const QRect& saved, const QList<QRect>& screens,
                     const QSize& minimum, const QSize& fallback) {
    if (screens.isEmpty()) return saved.isValid() ? saved : QRect(QPoint(), fallback);
    QRect screen = screens.first();
    qint64 largestOverlap = 0;
    for (const QRect& candidate : screens) {
        const QRect overlap = candidate.intersected(saved);
        const qint64 area = overlap.isValid() ? qint64(overlap.width()) * overlap.height() : 0;
        if (area > largestOverlap) {
            screen = candidate;
            largestOverlap = area;
        }
    }
    // Leave room for the native frame and keep a disconnected monitor's window
    // reachable. Geometry is expressed in Qt's device-independent coordinates.
    const QRect available = screen.adjusted(8, 8, -8, -8);
    const QSize requested = saved.isValid() ? saved.size() : fallback;
    const int width = qBound(minimum.width(), requested.width(), qMax(minimum.width(), available.width()));
    const int height = qBound(minimum.height(), requested.height(), qMax(minimum.height(), available.height()));
    const QPoint desired = largestOverlap ? saved.topLeft() :
        QPoint(available.center().x() - width / 2, available.center().y() - height / 2);
    return QRect(qBound(available.left(), desired.x(), qMax(available.left(), available.right() - width + 1)),
                 qBound(available.top(), desired.y(), qMax(available.top(), available.bottom() - height + 1)),
                 width, height);
}

inline void save(QSettings& settings, const QRect& geometry, bool windowed) {
    if (!windowed || !geometry.isValid()) return;
    settings.setValue("ui/windowGeometry", geometry);
    settings.sync();
}
}
