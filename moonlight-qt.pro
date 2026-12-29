TEMPLATE = subdirs

# Resolve platform compile tests before using their CONFIG results to build
# the subproject graph.
load(configure)
qtCompileTest(SL)
qtCompileTest(EGL)

SUBDIRS = \
    moonlight-common-c \
    qmdnsengine \
    app \
    h264bitstream

!config_SL {
    SUBDIRS += desktop_state_test
    desktop_state_test.file = tests/desktopstate/desktopstate.pro
    SUBDIRS += recent_session_test
    recent_session_test.file = tests/recentsession/recentsession.pro
    SUBDIRS += clipboard_stream_test
    clipboard_stream_test.file = tests/clipboardstream/clipboardstream.pro
    win32: clipboard_stream_test.depends = moonlight-common-c
    SUBDIRS += clipboard_manifest_test
    clipboard_manifest_test.file = tests/clipboardmanifest/clipboardmanifest.pro
    clipboard_manifest_test.depends = moonlight-common-c
}

# Build the dependencies in parallel before the final app
app.depends = qmdnsengine moonlight-common-c h264bitstream
win32:!winrt {
    SUBDIRS += AntiHooking
    app.depends += AntiHooking

    SUBDIRS += native_cursor_test
    native_cursor_test.file = tests/nativecursor/nativecursor.pro
    SUBDIRS += native_window_state_test
    native_window_state_test.file = tests/nativewindowstate/nativewindowstate.pro
}
