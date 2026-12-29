#pragma once

#include <QObject>
#include <QFont>
class QQmlApplicationEngine;

// Process-local appearance state. Only this facade writes the theme preference.
class DesktopUi final : public QObject {
    Q_OBJECT
    Q_PROPERTY(int themeMode READ themeMode WRITE setThemeMode NOTIFY appearanceChanged)
    Q_PROPERTY(bool dark READ dark NOTIFY appearanceChanged)
    Q_PROPERTY(QFont font READ font CONSTANT)
public:
    explicit DesktopUi(QObject* parent = nullptr);
    int themeMode() const { return m_Mode; }
    bool dark() const;
    QFont font() const;
    void setThemeMode(int mode);
    Q_INVOKABLE void restoreWindowGeometry(QObject* window);
    Q_INVOKABLE void saveWindowGeometry(QObject* window);
signals:
    void appearanceChanged();
private:
    void apply();
    int m_Mode = 0;
};

void registerDesktopUi(QQmlApplicationEngine& engine);
