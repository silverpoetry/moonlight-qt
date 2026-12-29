#include "desktopui.h"
#include "windowgeometry.h"
#include <QQmlApplicationEngine>
#include <QQuickImageProvider>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QStyleHints>
#include <QSettings>
#include <QPainter>
#include <QIcon>
#include <QImage>
#include <QScreen>
#include <QWindow>
#ifdef Q_OS_WIN32
#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <commoncontrols.h>
#endif

DesktopUi::DesktopUi(QObject* parent) : QObject(parent) {
    m_Mode = qBound(0, QSettings().value("ui/theme", 0).toInt(), 2);
    apply();
#if QT_VERSION >= QT_VERSION_CHECK(6, 5, 0)
    connect(QGuiApplication::styleHints(), &QStyleHints::colorSchemeChanged,
            this, &DesktopUi::appearanceChanged);
#endif
}
QFont DesktopUi::font() const {
    return QGuiApplication::font();
}

bool DesktopUi::dark() const {
#if QT_VERSION >= QT_VERSION_CHECK(6, 5, 0)
    return QGuiApplication::styleHints()->colorScheme() == Qt::ColorScheme::Dark;
#else
    return m_Mode == 2;
#endif
}
void DesktopUi::apply() {
#if QT_VERSION >= QT_VERSION_CHECK(6, 8, 0)
    QGuiApplication::styleHints()->setColorScheme(m_Mode == 1 ? Qt::ColorScheme::Light :
        m_Mode == 2 ? Qt::ColorScheme::Dark : Qt::ColorScheme::Unknown);
#endif
}
void DesktopUi::setThemeMode(int mode) {
    if (mode < 0 || mode > 2 || mode == m_Mode) return;
    m_Mode = mode;
    QSettings().setValue("ui/theme", mode);
    apply();
    emit appearanceChanged();
}

void DesktopUi::restoreWindowGeometry(QObject* object) {
    auto* window = qobject_cast<QWindow*>(object);
    if (!window) return;
    const QSize fallback = window->size();
    // Windows expands the client area when the native window is created.
    // Restore afterwards so that frame margins are not added again each run.
    window->create();
    QList<QRect> screens;
    if (QGuiApplication::primaryScreen()) screens.append(QGuiApplication::primaryScreen()->availableGeometry());
    for (QScreen* screen : QGuiApplication::screens()) {
        if (screen != QGuiApplication::primaryScreen()) screens.append(screen->availableGeometry());
    }
    window->setGeometry(WindowGeometry::restore(QSettings().value("ui/windowGeometry").toRect(),
        screens, window->minimumSize(), fallback));
}

void DesktopUi::saveWindowGeometry(QObject* object) {
    auto* window = qobject_cast<QWindow*>(object);
    if (!window) return;
    QSettings settings;
    WindowGeometry::save(settings, window->geometry(), window->visibility() == QWindow::Windowed);
}

namespace {
class FluentIcons final : public QQuickImageProvider {
public:
    FluentIcons() : QQuickImageProvider(Image) {
        const auto families = QFontDatabase::families();
        family = families.contains("Segoe Fluent Icons") ? "Segoe Fluent Icons" : "Segoe MDL2 Assets";
    }
    QImage requestImage(const QString& id, QSize* size, const QSize& requested) override {
        const auto parts = id.split('/');
        const auto dimensions = requested.isValid() ? requested : QSize(32, 32);
        QImage result(dimensions, QImage::Format_ARGB32_Premultiplied);
        result.fill(Qt::transparent);
        bool valid;
        const auto glyph = parts.value(0).toUInt(&valid, 16);
        if (valid) {
            QPainter painter(&result);
            painter.setRenderHint(QPainter::TextAntialiasing);
            QFont font(family);
            font.setPixelSize(qMin(dimensions.width(), dimensions.height()));
            painter.setFont(font);
            painter.setPen(parts.size() > 1 ? QColor("#" + parts[1]) : QColor(Qt::black));
            painter.drawText(result.rect(), Qt::AlignCenter, QString(QChar(static_cast<ushort>(glyph))));
        }
        if (size) *size = result.size();
        return result;
    }
private:
    QString family;
};

class DeviceImages final : public QQuickImageProvider {
public:
    DeviceImages() : QQuickImageProvider(Image) {
        // The stock shell desktop-PC icon still uses the legacy glossy artwork
        // on Windows 11. Use the same Fluent asset as the navigation instead.
        desktop = QIcon(":/res/fluent/e7f4.svg").pixmap(128, 128).toImage();
        if (desktop.isNull()) desktop = QIcon(":/res/desktop_windows-48px.svg").pixmap(128, 128).toImage();
        // Remove transparent padding introduced by the system jumbo icon list.
        QRect bounds;
        for (int y = 0; y < desktop.height(); ++y)
            for (int x = 0; x < desktop.width(); ++x)
                if (qAlpha(desktop.pixel(x, y)) > 8) bounds |= QRect(x, y, 1, 1);
        if (bounds.isValid()) desktop = desktop.copy(bounds);
    }
    QImage requestImage(const QString&, QSize* size, const QSize&) override {
        if (size) *size = desktop.size();
        return desktop;
    }
private:
    QImage desktop;
};
}

void registerDesktopUi(QQmlApplicationEngine& engine) {
    qmlRegisterSingletonType<DesktopUi>("MoonlightUi", 1, 0, "DesktopUi",
        [](QQmlEngine*, QJSEngine*) -> QObject* { return new DesktopUi(); });
    engine.addImageProvider("fluent", new FluentIcons());
    engine.addImageProvider("devices", new DeviceImages());
}
