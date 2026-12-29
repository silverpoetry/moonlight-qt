#include "recentsession.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <cstdio>
#include <stdexcept>

static void check(bool result) { if (!result) throw std::runtime_error("Recent-session policy failed"); }
int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    QTemporaryDir temporary;
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, temporary.path());
    QCoreApplication::setOrganizationName("MoonlightTests");
    QCoreApplication::setApplicationName("RecentSession");
    try {
        NvApp desktop; desktop.id = 1; desktop.name = "Desktop";
        NvApp game; game.id = 2; game.name = "Game";
        check(RecentSession::read("host").appId == 0);
        RecentSession::record("host", desktop);
        check(RecentSession::read("host").appId == 1);
        check(RecentSession::read("other").appId == 0);
        check(RecentSession::read("host").usedAt > 0);
        check(RecentSession::preferred({desktop, game}, 2, 1).id == 2);
        check(RecentSession::preferred({desktop, game}, 0, 1).id == 1);
        check(RecentSession::preferred({desktop, game}, 0, 99).id == 0);
        check(RecentSession::preferred({}, 44, 1).id == 44);
        desktop.hidden = true;
        check(RecentSession::preferred({desktop, game}, 0, 1).id == 0);
        game.directLaunch = true;
        check(RecentSession::preferred({desktop, game}, 0, 1).id == 2);
        std::puts("Recent-session policy: all tests passed");
        return 0;
    } catch (const std::exception& error) { std::fprintf(stderr, "%s\n", error.what()); return 1; }
}
