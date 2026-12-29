import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import MoonlightUi 1.0
import "Motion.js" as Motion
// Explicit import makes the deployment scanner retain the runtime-selected style.
import QtQuick.Controls.FluentWinUI3 as Fluent

import ComputerManager 1.0
import AutoUpdateChecker 1.0
import StreamingPreferences 1.0
import SystemProperties 1.0
import SdlGamepadKeyNavigation 1.0

ApplicationWindow {
    id: window
    property bool pollingActive: false
    property bool systemChecksStarted: false
    property double lastStreamDeactivationTime: 0

    // Set by SettingsView to force the back operation to pop all
    // pages except the initial view. This is required when doing
    // a retranslate() because AppView breaks for some reason.
    property bool clearOnBack: false
    property bool windowGeometryReady: false
    width: 1280
    height: 820
    minimumWidth: 700
    minimumHeight: 540
    flags: Qt.Window | (SystemProperties.isRunningWindows ? Qt.ExpandedClientAreaHint | Qt.NoTitleBarBackgroundHint | Qt.CustomizeWindowHint | Qt.WindowSystemMenuHint | Qt.WindowMinimizeButtonHint | Qt.WindowMaximizeButtonHint | Qt.WindowCloseButtonHint : 0)
    color: DesktopUi.dark ? "#202020" : "#f3f5fa"
    font: DesktopUi.font

    function scheduleWindowGeometrySave() {
        if (windowGeometryReady && visibility === Window.Windowed)
            windowGeometrySaveTimer.restart();
    }
    onXChanged: scheduleWindowGeometrySave()
    onYChanged: scheduleWindowGeometrySave()
    onWidthChanged: scheduleWindowGeometrySave()
    onHeightChanged: scheduleWindowGeometrySave()
    onClosing: {
        if (runConfigChecks) {
            DesktopUi.saveWindowGeometry(window);
            StreamingPreferences.save();
        }
    }
    Timer {
        id: windowGeometrySaveTimer
        interval: 250
        onTriggered: DesktopUi.saveWindowGeometry(window)
    }

    // This function runs prior to creation of the initial StackView item
    function doEarlyInit() {
        SdlGamepadKeyNavigation.enable();

        if (runConfigChecks) {
            deferredSystemChecksTimer.start();
        }
    }

    Component.onCompleted: {
        // Show the window according to the user's preferences
        if (SystemProperties.hasDesktopEnvironment) {
            DesktopUi.restoreWindowGeometry(window);
            if (StreamingPreferences.uiDisplayMode == StreamingPreferences.UI_MAXIMIZED) {
                window.showMaximized();
            } else if (StreamingPreferences.uiDisplayMode == StreamingPreferences.UI_FULLSCREEN) {
                window.showFullScreen();
            } else {
                window.show();
            }
        } else {
            window.showFullScreen();
        }
        windowGeometryReady = runConfigChecks;

        // Display any modal dialogs for configuration warnings
        if (runConfigChecks) {
            if (SystemProperties.isWow64) {
                wow64Dialog.open();
            }

            deferredSystemChecksTimer.start();
        }
    }

    function deferSystemChecksAfterStream() {
        lastStreamDeactivationTime = Date.now();
        if (deferredSystemChecksTimer.running) {
            deferredSystemChecksTimer.restart();
        }
    }

    Timer {
        id: deferredSystemChecksTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (runConfigChecks && !systemChecksStarted && stackView.currentItem) {
                if (stackView.currentItem.objectName === "streamSegue" || Date.now() - lastStreamDeactivationTime < 10000) {
                    deferredSystemChecksTimer.restart();
                    return;
                }

                SystemProperties.hasHardwareAccelerationChanged.connect(hasHardwareAccelerationChanged);
                SystemProperties.unmappedGamepadsChanged.connect(hasUnmappedGamepadsChanged);
                SystemProperties.startAsyncLoad();
                systemChecksStarted = true;
            }
        }
    }

    function hasHardwareAccelerationChanged() {
        if (!SystemProperties.hasHardwareAcceleration && StreamingPreferences.videoDecoderSelection !== StreamingPreferences.VDS_FORCE_SOFTWARE) {
            if (SystemProperties.isRunningXWayland) {
                xWaylandDialog.open();
            } else {
                noHwDecoderDialog.open();
            }
        }
    }

    function hasUnmappedGamepadsChanged() {
        if (SystemProperties.unmappedGamepads) {
            unmappedGamepadDialog.unmappedGamepads = SystemProperties.unmappedGamepads;
            unmappedGamepadDialog.open();
        }
    }

    // It would be better to use TextMetrics here, but it always lays out
    // the text slightly more compactly than real Text does in ToolTip,
    // causing unexpected line breaks to be inserted
    Text {
        id: tooltipTextLayoutHelper
        visible: false
        font: ToolTip.toolTip.font
        text: ToolTip.toolTip.text
    }

    // This configures the maximum width of the singleton attached QML ToolTip. If left unconstrained,
    // it will never insert a line break and just extend on forever.
    ToolTip.toolTip.contentWidth: Math.min(tooltipTextLayoutHelper.width, 400)

    function goBack() {
        if (clearOnBack) {
            // Pop all items except the first one
            stackView.pop(null);
            clearOnBack = false;
        } else {
            stackView.pop();
        }
    }

    DesktopStackView {
        id: stackView
        anchors.left: navigationPane.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.rightMargin: 12
        anchors.bottomMargin: 12
        clip: true
        background: Rectangle {
            radius: 8
            color: DesktopUi.dark ? "#272727" : "#fafafa"
            border.color: DesktopUi.dark ? "#303030" : "#e5e5e5"
        }
        focus: true

        Component.onCompleted: {
            // Perform our early initialization before constructing
            // the initial view and pushing it to the StackView
            doEarlyInit();
            push(initialView);
        }

        onCurrentItemChanged: {
            // Ensure focus travels to the next view when going back
            if (currentItem) {
                currentItem.forceActiveFocus();
            }
        }

        Keys.onEscapePressed: {
            if (depth > 1) {
                goBack();
            } else {
                quitConfirmationDialog.open();
            }
        }

        Keys.onBackPressed: {
            if (depth > 1) {
                goBack();
            } else {
                quitConfirmationDialog.open();
            }
        }

        Keys.onMenuPressed: {
            settingsButton.clicked();
        }

        // This is a keypress we've reserved for letting the
        // SdlGamepadKeyNavigation object tell us to show settings
        // when Menu is consumed by a focused control.
        Keys.onHangupPressed: {
            settingsButton.clicked();
        }
    }

    // This timer keeps us polling for 5 minutes of inactivity
    // to allow the user to work with Moonlight on a second display
    // while dealing with configuration issues. This will ensure
    // machines come online even if the input focus isn't on Moonlight.
    function pausePollingForStream() {
        inactivityTimer.stop();

        if (pollingActive) {
            ComputerManager.stopPollingAsync();
            pollingActive = false;
            return true;
        }

        return false;
    }

    function resumePollingAfterStream() {
        inactivityTimer.stop();

        if (visible && active && !pollingActive) {
            ComputerManager.startPolling();
            pollingActive = true;
        }
    }

    Timer {
        id: inactivityTimer
        interval: 5 * 60000
        onTriggered: {
            if (!active && pollingActive) {
                ComputerManager.stopPollingAsync();
                pollingActive = false;
            }
        }
    }

    onVisibleChanged: {
        // When we become invisible while streaming is going on,
        // stop polling immediately.
        if (!visible) {
            inactivityTimer.stop();

            if (pollingActive) {
                ComputerManager.stopPollingAsync();
                pollingActive = false;
            }
        } else if (active) {
            // When we become visible and active again, start polling
            inactivityTimer.stop();

            // Restart polling if it was stopped
            if (!pollingActive) {
                ComputerManager.startPolling();
                pollingActive = true;
            }
        }

        // Poll for gamepad input only when the window is in focus
        SdlGamepadKeyNavigation.notifyWindowFocus(visible && active);
    }

    onActiveChanged: {
        if (active) {
            // Stop the inactivity timer
            inactivityTimer.stop();

            // Restart polling if it was stopped
            if (!pollingActive) {
                ComputerManager.startPolling();
                pollingActive = true;
            }
        } else {
            // Start the inactivity timer to stop polling
            // if focus does not return within a few minutes.
            inactivityTimer.restart();
        }

        // Poll for gamepad input only when the window is in focus
        SdlGamepadKeyNavigation.notifyWindowFocus(visible && active);
    }

    function navigateTo(url, objectType) {
        var existingItem = stackView.find(function (item, index) {
            return item instanceof objectType;
        });

        if (existingItem !== null) {
            // Pop to the existing item
            stackView.pop(existingItem);
        } else {
            // Create a new item
            stackView.push(url);
        }
    }

    Rectangle {
        id: navigationPane
        visible: toolBar.visible
        enabled: visible
        width: visible ? (window.width < 900 ? 64 : 224) : 0
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        color: "transparent"
        Column {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 12
            spacing: 4
            NavigationItem {
                width: parent.width
                glyph: "e770"
                text: navigationPane.width > 100 ? qsTr("Computers") : ""
                selected: stackView.currentItem instanceof PcView
                Accessible.name: qsTr("Computers")
                onClicked: if (stackView.depth > 1)
                    stackView.pop(null)
            }
            NavigationItem {
                id: settingsButton
                width: parent.width
                glyph: "e713"
                text: navigationPane.width > 100 ? qsTr("Settings") : ""
                selected: stackView.currentItem instanceof SettingsView && navigationPane.width <= 100
                branchExpanded: stackView.currentItem instanceof SettingsView && navigationPane.width > 100
                Accessible.name: qsTr("Settings")
                onClicked: navigateTo("qrc:/gui/SettingsView.qml", SettingsView)
            }
            Item {
                id: settingsCategories
                width: parent.width
                height: categoryColumn.implicitHeight
                visible: height > 0
                Column {
                    id: categoryColumn
                    x: 20
                    width: parent.width - x
                    spacing: 4
                    Repeater {
                        model: stackView.currentItem instanceof SettingsView && navigationPane.width > 100 ? stackView.currentItem.categories : []
                        NavigationItem {
                            width: categoryColumn.width
                            subItem: true
                            showSelectionIndicator: false
                            glyph: stackView.currentItem instanceof SettingsView ? stackView.currentItem.categoryGlyphs[index] : "e713"
                            text: modelData
                            selected: stackView.currentItem instanceof SettingsView && !stackView.currentItem.searching && stackView.currentItem.currentCategory === index
                            onClicked: {
                                stackView.currentItem.searchText = "";
                                stackView.currentItem.currentCategory = index;
                            }
                        }
                    }
                }
                Rectangle {
                    // One indicator moves between leaves; the parent is an expanded heading.
                    x: categoryColumn.x
                    y: stackView.currentItem instanceof SettingsView ? stackView.currentItem.currentCategory * 44 + 11 : 11
                    width: 3
                    height: 18
                    radius: 1.5
                    color: window.palette.highlight
                    visible: stackView.currentItem instanceof SettingsView && !stackView.currentItem.searching
                    Behavior on y { NumberAnimation { duration: Motion.selectionDuration; easing.type: Easing.OutCubic } }
                }
            }
        }
        Column {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 12
            spacing: 4
            NavigationItem {
                width: parent.width
                glyph: "e897"
                text: navigationPane.width > 100 ? qsTr("Help") : ""
                Accessible.name: qsTr("Help")
                onClicked: Qt.openUrlExternally("https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide")
            }
            NavigationItem {
                width: parent.width
                glyph: "e946"
                text: navigationPane.width > 100 ? qsTr("About") : ""
                Accessible.name: qsTr("About")
                onClicked: aboutDialog.open()
            }
        }
    }
    Shortcut {
        sequence: StandardKey.Preferences
        onActivated: settingsButton.clicked()
    }
    Shortcut {
        id: newPcShortcut
        sequence: StandardKey.New
        enabled: stackView.currentItem instanceof PcView
        onActivated: addPcDialog.open()
    }
    Shortcut {
        id: helpShortcut
        sequence: StandardKey.HelpContents
        onActivated: Qt.openUrlExternally("https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide")
    }
    header: ToolBar {
        id: toolBar
        height: 48
        topPadding: 0
        bottomPadding: 0
        leftPadding: 0
        rightPadding: 0
        background: Rectangle {
            color: window.color
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onPressed: window.startSystemMove()
            onDoubleClicked: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized()
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: SystemProperties.isRunningWindows ? 150 : 12
            spacing: 10
            ToolButton {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                icon.source: "image://fluent/e72b"
                icon.width: 16
                icon.height: 16
                enabled: stackView.depth > 1
                Accessible.name: qsTr("Back")
                onClicked: goBack()
            }
            Label {
                text: "Moonlight"
                font.pixelSize: 14
                Layout.preferredWidth: 150
            }
            Item {
                Layout.fillWidth: true
            }
            TextField {
                id: globalSearch
                implicitHeight: 36
                leftPadding: 36
                rightPadding: 16
                background: Rectangle {
                    radius: 18
                    color: DesktopUi.dark ? "#2b2b2b" : "#ffffff"
                    border.color: globalSearch.activeFocus ? globalSearch.palette.highlight : DesktopUi.dark ? "#484848" : "#dfe2e8"
                    border.width: globalSearch.activeFocus ? 2 : 1
                }
                FluentIcon {
                    glyph: "e721"
                    width: 16; height: 16
                    anchors.left: parent.left
                    anchors.leftMargin: 13
                    anchors.verticalCenter: parent.verticalCenter
                    color: globalSearch.palette.text
                }
                visible: stackView.currentItem instanceof SettingsView || stackView.currentItem instanceof PcView
                Layout.fillWidth: true
                Layout.preferredWidth: 520
                Layout.maximumWidth: 640
                Layout.minimumWidth: 150
                placeholderText: stackView.currentItem instanceof SettingsView ? qsTr("Search settings") : qsTr("Search hosts")
                text: visible && stackView.currentItem ? stackView.currentItem.searchText : ""
                selectByMouse: true
                Accessible.name: placeholderText
                onTextEdited: if (visible)
                    stackView.currentItem.searchText = text
                Keys.onEscapePressed: {
                    if (text) {
                        stackView.currentItem.searchText = "";
                        event.accepted = true;
                    } else
                        event.accepted = false;
                }
            }
            Item {
                Layout.fillWidth: true
            }
            ToolButton {
                id: gamepadSettingsButton
                visible: stackView.currentItem instanceof SettingsView
                Layout.preferredHeight: 32
                leftPadding: 10
                rightPadding: 10
                text: qsTr("Gamepad")
                font.pixelSize: 12
                display: AbstractButton.TextBesideIcon
                icon.source: "image://fluent/e7fc"
                icon.width: 16
                icon.height: 16
                ToolTip.text: qsTr("Gamepad settings")
                ToolTip.visible: hovered
                Accessible.name: ToolTip.text
                onClicked: stackView.currentItem.currentCategory = 3
            }
            ToolButton {
                id: updateButton
                Layout.preferredHeight: 32
                leftPadding: 10
                rightPadding: 10
                property string browserUrl: ""
                text: qsTr("Update")
                font.pixelSize: 12
                display: AbstractButton.TextBesideIcon
                icon.source: "image://fluent/e896"
                icon.width: 16
                icon.height: 16
                visible: false
                Accessible.name: qsTr("Update available")
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Update available")
                onClicked: Qt.openUrlExternally(browserUrl)
                Component.onCompleted: {
                    AutoUpdateChecker.onUpdateAvailable.connect(function (version, url) {
                        browserUrl = url;
                        visible = true;
                    });
                    AutoUpdateChecker.start();
                }
            }
        }
    }
    NavigableMessageDialog {
        id: aboutDialog
        title: qsTr("About Moonlight")
        text: "Moonlight\n" + qsTr("Version %1").arg(SystemProperties.versionString)
        standardButtons: Dialog.Ok
    }

    ErrorMessageDialog {
        id: noHwDecoderDialog
        text: qsTr("No functioning hardware accelerated video decoder was detected by Moonlight. " + "Your streaming performance may be severely degraded in this configuration.")
        helpText: qsTr("Click the Help button for more information on solving this problem.")
        helpUrl: "https://github.com/moonlight-stream/moonlight-docs/wiki/Fixing-Hardware-Decoding-Problems"
    }

    ErrorMessageDialog {
        id: xWaylandDialog
        text: qsTr("Hardware acceleration doesn't work on XWayland. Continuing on XWayland may result in poor streaming performance. " + "Try running with QT_QPA_PLATFORM=wayland or switch to X11.")
        helpText: qsTr("Click the Help button for more information.")
        helpUrl: "https://github.com/moonlight-stream/moonlight-docs/wiki/Fixing-Hardware-Decoding-Problems"
    }

    NavigableMessageDialog {
        id: wow64Dialog
        standardButtons: Dialog.Ok | Dialog.Cancel
        text: qsTr("This version of Moonlight isn't optimized for your PC. Please download the '%1' version of Moonlight for the best streaming performance.").arg(SystemProperties.friendlyNativeArchName)
        onAccepted: {
            Qt.openUrlExternally("https://github.com/moonlight-stream/moonlight-qt/releases");
        }
    }

    ErrorMessageDialog {
        id: unmappedGamepadDialog
        property string unmappedGamepads: ""
        text: qsTr("Moonlight detected gamepads without a mapping:") + "\n" + unmappedGamepads
        helpTextSeparator: "\n\n"
        helpText: qsTr("Click the Help button for information on how to map your gamepads.")
        helpUrl: "https://github.com/moonlight-stream/moonlight-docs/wiki/Gamepad-Mapping"
    }

    // This dialog appears when quitting via keyboard or gamepad button
    NavigableMessageDialog {
        id: quitConfirmationDialog
        standardButtons: Dialog.Yes | Dialog.No
        text: qsTr("Are you sure you want to quit?")
        // For keyboard/gamepad navigation
        onAccepted: Qt.quit()
    }

    // HACK: This belongs in StreamSegue but keeping a dialog around after the parent
    // dies can trigger bugs in Qt 5.12 that cause the app to crash. For now, we will
    // host this dialog in a QML component that is never destroyed.
    //
    // To repro: Start a stream, cut the network connection to trigger the "Connection
    // terminated" dialog, wait until the app grid times out back to the PC grid, then
    // try to dismiss the dialog.
    ErrorMessageDialog {
        id: streamSegueErrorDialog

        property bool quitAfter: false

        onClosed: {
            if (quitAfter) {
                Qt.quit();
            }

            // StreamSegue assumes its dialog will be re-created each time we
            // start streaming, so fake it by wiping out the text each time.
            text = "";
        }
    }

    NavigableDialog {
        id: addPcDialog
        property string label: qsTr("Enter the IP address of your host PC:")

        standardButtons: Dialog.Ok | Dialog.Cancel

        onOpened: {
            // Force keyboard focus on the textbox so keyboard navigation works
            editText.forceActiveFocus();
        }

        onClosed: {
            editText.clear();
        }

        onAccepted: {
            if (editText.text) {
                ComputerManager.addNewHostManually(editText.text.trim());
            }
        }

        ColumnLayout {
            Label {
                text: addPcDialog.label
                font.bold: true
            }

            TextField {
                id: editText
                Layout.fillWidth: true
                focus: true

                Keys.onReturnPressed: {
                    addPcDialog.accept();
                }

                Keys.onEnterPressed: {
                    addPcDialog.accept();
                }
            }
        }
    }
}
