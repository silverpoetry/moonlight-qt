QT += core network
QT -= gui
TEMPLATE = app
TARGET = clipboard-stream-test
CONFIG += console c++17 testcase
CONFIG -= app_bundle
include(../../globaldefs.pri)
SOURCES += main.cpp http.cpp ../../app/streaming/clipboardfilestream.cpp ../../app/backend/clipboardhttpstream.cpp
HEADERS += ../../app/streaming/clipboardfilestream.h
INCLUDEPATH += ../../app/streaming ../../app/backend

win32 {
    SOURCES += virtualfiles.cpp ../../app/streaming/clipboardvirtualfiles_win.cpp ../../app/streaming/clipboardfilemanifest.cpp
    INCLUDEPATH += ../../moonlight-common-c/moonlight-common-c/src
    LIBS += -lole32 -luuid -luser32 -lshell32
    CONFIG(release, debug|release): LIBS += -L$$OUT_PWD/../../moonlight-common-c/release/ -lmoonlight-common-c
    else: LIBS += -L$$OUT_PWD/../../moonlight-common-c/debug/ -lmoonlight-common-c
}
