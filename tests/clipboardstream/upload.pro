QT += core gui network
TEMPLATE = app
TARGET = clipboard-upload-test
CONFIG += console c++17 release
CONFIG -= debug_and_release app_bundle
include(../../globaldefs.pri)
INCLUDEPATH += ../../app/backend ../../moonlight-common-c/moonlight-common-c/src
SOURCES += upload.cpp ../../app/backend/nvhttp.cpp ../../app/backend/nvaddress.cpp ../../app/backend/nvapp.cpp ../../app/backend/clipboardhttpstream.cpp
HEADERS += ../../app/backend/nvhttp.h
LIBS += -L$$PWD/../../build/build-x64-release/moonlight-common-c/release -lmoonlight-common-c -L$$PWD/../../libs/windows/lib/x64 -llibcrypto -lws2_32 -lbcrypt -lwinmm
