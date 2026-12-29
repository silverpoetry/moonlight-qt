QT += core
QT -= gui
TEMPLATE = app
TARGET = desktop-state-test
CONFIG += console c++17 testcase
CONFIG -= app_bundle
SOURCES += main.cpp
INCLUDEPATH += ../../app/gui
