#include "desktopui.h"
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QScreen>
#include <QSettings>
#include <QTemporaryDir>
#include <QEventLoop>
#include <QTimer>
#include <QWindow>
#include <cstdio>
#include <stdexcept>

int main(int argc, char** argv) {
    QGuiApplication app(argc, argv);
    app.setQuitOnLastWindowClosed(false);
#if defined(Q_OS_WIN) && QT_VERSION >= QT_VERSION_CHECK(6, 9, 0)
    if (QGuiApplication::platformName() != "windows") {
        std::puts("Native window restore test requires the Windows platform plugin");
        return 0;
    }
    QTemporaryDir directory;
    QCoreApplication::setOrganizationName("MoonlightTests");
    QCoreApplication::setApplicationName("NativeWindowState");
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, directory.path());
    QSettings::setPath(QSettings::IniFormat, QSettings::SystemScope, directory.path());
    QQuickStyle::setStyle("FluentWinUI3");
    const QRect available = QGuiApplication::primaryScreen()->availableGeometry();
    QRect expected(0, 0, qMin(900, available.width() - 32), qMin(600, available.height() - 32));
    expected.moveCenter(available.center());
    QSettings().setValue("ui/windowGeometry", expected);
    try {
        for (int run = 0; run < 2; ++run) {
            QQmlApplicationEngine engine;
            engine.loadData("import QtQuick\nimport QtQuick.Controls\nApplicationWindow { width:1280; height:820; minimumWidth:700; minimumHeight:540 }");
            if (engine.rootObjects().isEmpty()) throw std::runtime_error("ApplicationWindow failed to load");
            auto* window = qobject_cast<QWindow*>(engine.rootObjects().first());
            window->setFlags(Qt::Window | Qt::ExpandedClientAreaHint | Qt::NoTitleBarBackgroundHint | Qt::CustomizeWindowHint |
                Qt::WindowSystemMenuHint | Qt::WindowMinimizeButtonHint | Qt::WindowMaximizeButtonHint | Qt::WindowCloseButtonHint);
            DesktopUi ui;
            ui.restoreWindowGeometry(window);
            window->show();
            QEventLoop loop;
            QTimer::singleShot(150, &loop, &QEventLoop::quit);
            loop.exec();
            if (window->geometry() != expected) throw std::runtime_error("Native frame changed restored client geometry");
            ui.saveWindowGeometry(window);
            window->close();
            if (QSettings().value("ui/windowGeometry").toRect() != expected) throw std::runtime_error("Restart introduced geometry drift");
        }
        std::puts("Native window restore passed: exact geometry across two expanded-client-area launches");
        return 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr, "%s\n", error.what());
        return 1;
    }
#else
    std::puts("Native window restore test is only applicable to Windows with Qt 6.9+");
    return 0;
#endif
}
