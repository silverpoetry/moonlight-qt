#include "windowgeometry.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <cstdio>
#include <stdexcept>

static void check(bool passed, const char* message) {
    if (!passed) throw std::runtime_error(message);
}
int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    QTemporaryDir directory;
    try {
        const QSize minimum(700, 540), fallback(1280, 820);
        const QList<QRect> screens {QRect(0, 0, 1920, 1040), QRect(-1280, 0, 1280, 984)};
        const QRect resized(120, 90, 900, 650);
        check(WindowGeometry::restore(resized, screens, minimum, fallback) == resized, "Resized window was not preserved");
        const QRect second(-1200, 60, 1000, 700);
        check(WindowGeometry::restore(second, screens, minimum, fallback) == second, "Negative monitor coordinates were lost");
        const QRect disconnected = WindowGeometry::restore(QRect(4000, 100, 900, 650), screens, minimum, fallback);
        check(screens.first().contains(disconnected) && disconnected.size() == resized.size(), "Disconnected monitor was not recovered");
        const QRect oversized = WindowGeometry::restore(QRect(0, 0, 3840, 2160), {QRect(0, 0, 1280, 760)}, minimum, fallback);
        check(QRect(0, 0, 1280, 760).contains(oversized), "Saved size exceeds current work area");
        const QRect firstRun = WindowGeometry::restore({}, {QRect(0, 0, 1280, 760)}, minimum, fallback);
        check(firstRun.size() == QSize(1264, 744), "Default window does not fit available work area");
        const QString file = directory.filePath("settings.ini");
        {
            QSettings settings(file, QSettings::IniFormat);
            WindowGeometry::save(settings, resized, true);
            WindowGeometry::save(settings, QRect(0, 0, 1920, 1080), false);
            WindowGeometry::save(settings, {}, true);
        }
        QSettings reopened(file, QSettings::IniFormat);
        check(reopened.value("ui/windowGeometry").toRect() == resized, "Maximized/hidden state overwrote restored geometry");
        std::puts("Desktop window state tests passed: restart, monitors, clamping, normal-state preservation");
        return 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr, "%s\n", error.what());
        return 1;
    }
}
