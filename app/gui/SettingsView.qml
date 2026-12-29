import QtQuick 2.9
import QtQuick.Controls 2.2
import QtQuick.Layouts 1.2
import QtQuick.Window 2.2

import StreamingPreferences 1.0
import ComputerManager 1.0
import SdlGamepadKeyNavigation 1.0
import SystemProperties 1.0
import MoonlightUi 1.0
import "Motion.js" as Motion

Item {
    id: settingsPage
    objectName: qsTr("Settings")
    signal languageChanged
    property int currentCategory: 0
    readonly property var categories: [qsTr("Picture"), qsTr("Audio"), qsTr("Keyboard, mouse and touch"), qsTr("Gamepad"), qsTr("Clipboard and files"), qsTr("Host and connection"), qsTr("Appearance"), qsTr("Diagnostics")]
    readonly property bool compact: window.width < 900
    readonly property var categoryGlyphs: ["e7f4", "e767", "e765", "e7fc", "e77f", "e774", "e771", "e9d9"]
    property alias searchText: settingsSearch.text
    property var scrollPositions: ({})
    property int previousCategory: 0
    readonly property real contentOffset: categoryEntrance.offset
    readonly property real contentOpacity: categoryEntrance.contentOpacity
    readonly property bool searching: searchText.length > 0
    onSearchingChanged: categoryEntrance.restart()

    ContentEntrance {
        id: categoryEntrance
    }

    onCurrentCategoryChanged: {
        autoScrollAnimation.stop();
        scrollPositions[previousCategory] = settingsScroll.contentY;
        previousCategory = currentCategory;
        settingsScroll.contentY = scrollPositions[currentCategory] || 0;
        categoryEntrance.restart();
    }
    StackView.onActivated: {
        SdlGamepadKeyNavigation.setUiNavMode(true);
        if (SdlGamepadKeyNavigation.getConnectedGamepads() > 0) {
            if (compact)
                categoryPicker.forceActiveFocus(Qt.TabFocusReason);
            else
                settingsSearch.forceActiveFocus(Qt.TabFocusReason);
        }
    }
    StackView.onDeactivating: {
        SdlGamepadKeyNavigation.setUiNavMode(false);
        StreamingPreferences.save();
    }
    Component.onDestruction: StreamingPreferences.save()

    RowLayout {
        id: pageHeading
        opacity: settingsPage.contentOpacity
        transform: Translate { y: settingsPage.contentOffset }
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 28
        Label {
            text: settingsPage.searchText ? qsTr("Search results") : settingsPage.categories[settingsPage.currentCategory]
            font.pixelSize: 28
            font.weight: Font.DemiBold
            Layout.fillWidth: true
        }
        TextField {
            id: settingsSearch
            visible: false
            Layout.preferredWidth: Math.min(240, settingsPage.width * 0.4)
            placeholderText: qsTr("Search settings")
            Accessible.name: placeholderText
            selectByMouse: true
            onTextChanged: settingsScroll.contentY = 0
            Keys.onEscapePressed: {
                if (text) {
                    text = "";
                    event.accepted = true;
                } else
                    event.accepted = false;
            }
        }
    }
    DesktopComboBox {
        id: categoryPicker
        opacity: settingsPage.contentOpacity
        transform: Translate { y: settingsPage.contentOffset }
        anchors.top: pageHeading.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12
        visible: settingsPage.compact
        model: settingsPage.categories
        currentIndex: settingsPage.currentCategory
        onActivated: settingsPage.currentCategory = currentIndex
        Accessible.name: qsTr("Settings category")
    }
    Flickable {
        id: settingsScroll
        opacity: settingsPage.contentOpacity
        transform: Translate { y: settingsPage.contentOffset }
        anchors.top: settingsPage.compact ? categoryPicker.bottom : pageHeading.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 28
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: settingsColumn.height
        ScrollBar.vertical: ScrollBar {}
        NumberAnimation on contentY {
            id: autoScrollAnimation
            duration: 100
        }
        Column {
            id: settingsColumn
            width: Math.min(settingsScroll.width - 12, 1040)
            spacing: 18
            SettingsSection {
                id: basicSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 0 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Picture and display")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    Label {
                        id: resFPStitle
                        visible: false
                        width: parent.width
                        text: qsTr("Resolution and FPS")
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    Label {
                        id: resFPSdesc
                        visible: false
                        width: parent.width
                        text: qsTr("Setting values too high for your PC or network connection may cause lag, stuttering, or errors.")
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }

                    SettingsRow {
                        title: qsTr("Resolution")
                        description: ""
                        glyph: "e7f4"
                        AutoResizingComboBox {
                            width: parent.width
                            id: resolutionComboBox
                            property int lastIndexValue

                            function addDetectedResolution(friendlyNamePrefix, rect) {
                                var indexToAdd = 0;
                                for (var j = 0; j < resolutionComboBox.count; j++) {
                                    var existing_width = parseInt(resolutionListModel.get(j).video_width);
                                    var existing_height = parseInt(resolutionListModel.get(j).video_height);

                                    if (rect.width === existing_width && rect.height === existing_height) {
                                        // Duplicate entry, skip
                                        indexToAdd = -1;
                                        break;
                                    } else if (rect.width * rect.height > existing_width * existing_height) {
                                        // Candidate entrypoint after this entry
                                        indexToAdd = j + 1;
                                    }
                                }

                                // Insert this display's resolution if it's not a duplicate
                                if (indexToAdd >= 0) {
                                    resolutionListModel.insert(indexToAdd, {
                                        "text": friendlyNamePrefix + " (" + rect.width + "x" + rect.height + ")",
                                        "video_width": "" + rect.width,
                                        "video_height": "" + rect.height,
                                        "resolution_selection": StreamingPreferences.RS_NATIVE,
                                        "is_custom": false
                                    });
                                }
                            }

                            function updatePresetResolution(index) {
                                var selection = parseInt(resolutionListModel.get(index).resolution_selection);
                                if (selection >= StreamingPreferences.RS_720P && selection <= StreamingPreferences.RS_4K) {
                                    var rect = StreamingPreferences.getResolutionForSelection(selection, 0, 0);
                                    resolutionListModel.setProperty(index, "video_width", "" + rect.width);
                                    resolutionListModel.setProperty(index, "video_height", "" + rect.height);
                                }
                            }

                            // ignore setting the index at first, and actually set it when the component is loaded
                            Component.onCompleted: {
                                // Refresh display data before using it to build the list
                                SystemProperties.refreshDisplays();

                                for (var presetIndex = 0; presetIndex < resolutionListModel.count; presetIndex++) {
                                    updatePresetResolution(presetIndex);
                                }

                                // Add native and safe area resolutions for all attached displays
                                var done = false;
                                for (var displayIndex = 0; !done; displayIndex++) {
                                    var screenRect = SystemProperties.getNativeResolution(displayIndex);
                                    var safeAreaRect = SystemProperties.getSafeAreaResolution(displayIndex);

                                    if (screenRect.width === 0) {
                                        // Exceeded max count of displays
                                        done = true;
                                        break;
                                    }

                                    addDetectedResolution(qsTr("Native"), screenRect);
                                    addDetectedResolution(qsTr("Native (Excluding Notch)"), safeAreaRect);
                                }

                                // Prune resolutions that are over the decoder's maximum
                                var max_pixels = SystemProperties.maximumResolution.width * SystemProperties.maximumResolution.height;
                                if (max_pixels > 0) {
                                    for (var j = 0; j < resolutionComboBox.count; j++) {
                                        var existing_width = parseInt(resolutionListModel.get(j).video_width);
                                        var existing_height = parseInt(resolutionListModel.get(j).video_height);

                                        if (existing_width * existing_height > max_pixels) {
                                            resolutionListModel.remove(j);
                                            j--;
                                        }
                                    }
                                }

                                // load the saved selection, and iterate through the ComboBox until a match is found
                                // and set it to that index.
                                var saved_width = StreamingPreferences.width;
                                var saved_height = StreamingPreferences.height;
                                var saved_selection = StreamingPreferences.resolutionSelection;
                                var index_set = false;
                                for (var i = 0; i < resolutionListModel.count; i++) {
                                    var el_width = parseInt(resolutionListModel.get(i).video_width);
                                    var el_height = parseInt(resolutionListModel.get(i).video_height);
                                    var el_selection = parseInt(resolutionListModel.get(i).resolution_selection);

                                    if ((saved_selection >= StreamingPreferences.RS_720P && saved_selection <= StreamingPreferences.RS_4K && saved_selection === el_selection) || (saved_width === el_width && saved_height === el_height && saved_selection === el_selection)) {
                                        currentIndex = i;
                                        index_set = true;
                                        break;
                                    }
                                }

                                if (!index_set) {
                                    // We did not find a match. This must be a custom resolution.
                                    resolutionListModel.append({
                                        "text": qsTr("Custom") + " (" + StreamingPreferences.width + "x" + StreamingPreferences.height + ")",
                                        "video_width": "" + StreamingPreferences.width,
                                        "video_height": "" + StreamingPreferences.height,
                                        "resolution_selection": StreamingPreferences.RS_CUSTOM,
                                        "is_custom": true
                                    });
                                    currentIndex = resolutionListModel.count - 1;
                                } else {
                                    resolutionListModel.append({
                                        "text": qsTr("Custom"),
                                        "video_width": "",
                                        "video_height": "",
                                        "resolution_selection": StreamingPreferences.RS_CUSTOM,
                                        "is_custom": true
                                    });
                                }

                                // Since we don't call activate() here, we need to trigger
                                // width calculation manually
                                recalculateWidth();

                                lastIndexValue = currentIndex;
                            }
                            maximumWidth: parent.width
                            textRole: "text"
                            model: ListModel {
                                id: resolutionListModel
                                // Other elements may be added at runtime
                                // based on attached display resolution
                                ListElement {
                                    text: qsTr("720p")
                                    video_width: ""
                                    video_height: ""
                                    resolution_selection: 0
                                    is_custom: false
                                }
                                ListElement {
                                    text: qsTr("1080p")
                                    video_width: ""
                                    video_height: ""
                                    resolution_selection: 1
                                    is_custom: false
                                }
                                ListElement {
                                    text: qsTr("1440p")
                                    video_width: ""
                                    video_height: ""
                                    resolution_selection: 2
                                    is_custom: false
                                }
                                ListElement {
                                    text: qsTr("4K")
                                    video_width: ""
                                    video_height: ""
                                    resolution_selection: 3
                                    is_custom: false
                                }
                            }

                            function updateBitrateForSelection() {
                                var selectedWidth = parseInt(resolutionListModel.get(currentIndex).video_width);
                                var selectedHeight = parseInt(resolutionListModel.get(currentIndex).video_height);
                                var selectedResolution = parseInt(resolutionListModel.get(currentIndex).resolution_selection);

                                // Only modify the bitrate if the values actually changed
                                if (StreamingPreferences.width !== selectedWidth || StreamingPreferences.height !== selectedHeight || StreamingPreferences.resolutionSelection !== selectedResolution) {
                                    StreamingPreferences.setResolutionSelection(selectedResolution, selectedWidth, selectedHeight);

                                    if (StreamingPreferences.autoAdjustBitrate) {
                                        StreamingPreferences.bitrateKbps = StreamingPreferences.getDefaultBitrate(StreamingPreferences.width, StreamingPreferences.height, StreamingPreferences.fps, StreamingPreferences.enableYUV444);
                                    }
                                }

                                lastIndexValue = currentIndex;
                            }

                            // ::onActivated must be used, as it only listens for when the index is changed by a human
                            onActivated: {
                                if (resolutionListModel.get(currentIndex).is_custom) {
                                    customResolutionDialog.open();
                                } else {
                                    updateBitrateForSelection();
                                }
                            }

                            NavigableDialog {
                                id: customResolutionDialog
                                standardButtons: Dialog.Ok | Dialog.Cancel
                                onOpened: {
                                    // Force keyboard focus on the textbox so keyboard navigation works
                                    widthField.forceActiveFocus();

                                    // standardButton() was added in Qt 5.10, so we must check for it first
                                    if (customResolutionDialog.standardButton) {
                                        customResolutionDialog.standardButton(Dialog.Ok).enabled = customResolutionDialog.isInputValid();
                                    }
                                }

                                onClosed: {
                                    widthField.clear();
                                    heightField.clear();
                                }

                                onRejected: {
                                    resolutionComboBox.currentIndex = resolutionComboBox.lastIndexValue;
                                }

                                function isInputValid() {
                                    // If we have text in either textbox that isn't valid,
                                    // reject the input.
                                    if ((!widthField.acceptableInput && widthField.text) || (!heightField.acceptableInput && heightField.text)) {
                                        return false;
                                    }

                                    // The textboxes need to have text or placeholder text
                                    if ((!widthField.text && !widthField.placeholderText) || (!heightField.text && !heightField.placeholderText)) {
                                        return false;
                                    }

                                    return true;
                                }

                                onAccepted: {
                                    // Reject if there's invalid input
                                    if (!isInputValid()) {
                                        reject();
                                        return;
                                    }

                                    var width = widthField.text ? widthField.text : widthField.placeholderText;
                                    var height = heightField.text ? heightField.text : heightField.placeholderText;

                                    // Find and update the custom entry
                                    for (var i = 0; i < resolutionListModel.count; i++) {
                                        if (resolutionListModel.get(i).is_custom) {
                                            resolutionListModel.setProperty(i, "video_width", width);
                                            resolutionListModel.setProperty(i, "video_height", height);
                                            resolutionListModel.setProperty(i, "resolution_selection", StreamingPreferences.RS_CUSTOM);
                                            resolutionListModel.setProperty(i, "text", qsTr("Custom") + " (" + width + "x" + height + ")");

                                            // Now update the bitrate using the custom resolution
                                            resolutionComboBox.currentIndex = i;
                                            resolutionComboBox.updateBitrateForSelection();

                                            // Update the combobox width too
                                            resolutionComboBox.recalculateWidth();
                                            break;
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Label {
                                        text: qsTr("Custom resolutions are not officially supported by GeForce Experience, so it will not set your host display resolution. You will need to set it manually while in game.") + "\n\n" + qsTr("Resolutions that are not supported by your client or host PC may cause streaming errors.") + "\n"
                                        wrapMode: Label.WordWrap
                                        Layout.maximumWidth: 300
                                    }

                                    Label {
                                        text: qsTr("Enter a custom resolution:")
                                        font.bold: true
                                    }

                                    RowLayout {
                                        TextField {
                                            id: widthField
                                            maximumLength: 5
                                            inputMethodHints: Qt.ImhDigitsOnly
                                            placeholderText: resolutionListModel.get(resolutionComboBox.currentIndex).video_width
                                            validator: IntValidator {
                                                bottom: 256
                                                top: 8192
                                            }
                                            focus: true

                                            onTextChanged: {
                                                // standardButton() was added in Qt 5.10, so we must check for it first
                                                if (customResolutionDialog.standardButton) {
                                                    customResolutionDialog.standardButton(Dialog.Ok).enabled = customResolutionDialog.isInputValid();
                                                }
                                            }

                                            Keys.onReturnPressed: {
                                                customResolutionDialog.accept();
                                            }

                                            Keys.onEnterPressed: {
                                                customResolutionDialog.accept();
                                            }
                                        }

                                        Label {
                                            text: "x"
                                            font.bold: true
                                        }

                                        TextField {
                                            id: heightField
                                            maximumLength: 5
                                            inputMethodHints: Qt.ImhDigitsOnly
                                            placeholderText: resolutionListModel.get(resolutionComboBox.currentIndex).video_height
                                            validator: IntValidator {
                                                bottom: 256
                                                top: 8192
                                            }

                                            onTextChanged: {
                                                // standardButton() was added in Qt 5.10, so we must check for it first
                                                if (customResolutionDialog.standardButton) {
                                                    customResolutionDialog.standardButton(Dialog.Ok).enabled = customResolutionDialog.isInputValid();
                                                }
                                            }

                                            Keys.onReturnPressed: {
                                                customResolutionDialog.accept();
                                            }

                                            Keys.onEnterPressed: {
                                                customResolutionDialog.accept();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    SettingsRow {
                        title: qsTr("Frame rate")
                        description: ""
                        glyph: "e916"
                        AutoResizingComboBox {
                            width: parent.width
                            id: fpsComboBox
                            property int lastIndexValue

                            function updateBitrateForSelection() {
                                // Only modify the bitrate if the values actually changed
                                var selectedFps = parseInt(model.get(fpsComboBox.currentIndex).video_fps);
                                if (StreamingPreferences.fps !== selectedFps) {
                                    StreamingPreferences.fps = selectedFps;

                                    if (StreamingPreferences.autoAdjustBitrate) {
                                        StreamingPreferences.bitrateKbps = StreamingPreferences.getDefaultBitrate(StreamingPreferences.width, StreamingPreferences.height, StreamingPreferences.fps, StreamingPreferences.enableYUV444);
                                    }
                                }

                                lastIndexValue = currentIndex;
                            }

                            NavigableDialog {
                                id: customFpsDialog
                                function isInputValid() {
                                    // If we have text that isn't valid, reject the input.
                                    if (!fpsField.acceptableInput && fpsField.text) {
                                        return false;
                                    }

                                    // The textbox needs to have text or placeholder text
                                    if (!fpsField.text && !fpsField.placeholderText) {
                                        return false;
                                    }

                                    return true;
                                }
                                standardButtons: Dialog.Ok | Dialog.Cancel
                                onOpened: {
                                    // Force keyboard focus on the textbox so keyboard navigation works
                                    fpsField.forceActiveFocus();

                                    // standardButton() was added in Qt 5.10, so we must check for it first
                                    if (customFpsDialog.standardButton) {
                                        customFpsDialog.standardButton(Dialog.Ok).enabled = customFpsDialog.isInputValid();
                                    }
                                }

                                onClosed: {
                                    fpsField.clear();
                                }

                                onRejected: {
                                    fpsComboBox.currentIndex = fpsComboBox.lastIndexValue;
                                }

                                onAccepted: {
                                    // Reject if there's invalid input
                                    if (!isInputValid()) {
                                        reject();
                                        return;
                                    }

                                    var fps = fpsField.text ? fpsField.text : fpsField.placeholderText;

                                    // Find and update the custom entry
                                    for (var i = 0; i < fpsListModel.count; i++) {
                                        if (fpsListModel.get(i).is_custom) {
                                            fpsListModel.setProperty(i, "video_fps", fps);
                                            fpsListModel.setProperty(i, "text", qsTr("Custom (%1 FPS)").arg(fps));

                                            // Now update the bitrate using the custom resolution
                                            fpsComboBox.currentIndex = i;
                                            fpsComboBox.updateBitrateForSelection();

                                            // Update the combobox width too
                                            fpsComboBox.recalculateWidth();
                                            break;
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Label {
                                        text: qsTr("Enter a custom frame rate:")
                                        font.bold: true
                                    }

                                    RowLayout {
                                        TextField {
                                            id: fpsField
                                            maximumLength: 4
                                            inputMethodHints: Qt.ImhDigitsOnly
                                            placeholderText: fpsListModel.get(fpsComboBox.currentIndex).video_fps
                                            validator: IntValidator {
                                                bottom: 10
                                                top: 9999
                                            }
                                            focus: true

                                            onTextChanged: {
                                                // standardButton() was added in Qt 5.10, so we must check for it first
                                                if (customFpsDialog.standardButton) {
                                                    customFpsDialog.standardButton(Dialog.Ok).enabled = customFpsDialog.isInputValid();
                                                }
                                            }

                                            Keys.onReturnPressed: {
                                                customFpsDialog.accept();
                                            }

                                            Keys.onEnterPressed: {
                                                customFpsDialog.accept();
                                            }
                                        }
                                    }
                                }
                            }

                            function addRefreshRateOrdered(fpsListModel, refreshRate, description, custom) {
                                var indexToAdd = 0;
                                for (var j = 0; j < fpsListModel.count; j++) {
                                    var existing_fps = parseInt(fpsListModel.get(j).video_fps);

                                    if (refreshRate === existing_fps || (custom && fpsListModel.get(j).is_custom)) {
                                        // Duplicate entry, skip
                                        indexToAdd = -1;
                                        break;
                                    } else if (refreshRate > existing_fps) {
                                        // Candidate entrypoint after this entry
                                        indexToAdd = j + 1;
                                    }
                                }

                                // Insert this frame rate if it's not a duplicate
                                if (indexToAdd >= 0) {
                                    // Custom values always go at the end of the list
                                    if (custom) {
                                        indexToAdd = fpsListModel.count;
                                    }

                                    fpsListModel.insert(indexToAdd, {
                                        "text": description,
                                        "video_fps": "" + refreshRate,
                                        "is_custom": custom
                                    });
                                }

                                return indexToAdd;
                            }

                            function reinitialize() {
                                // Add native refresh rate for all attached displays
                                var done = false;
                                for (var displayIndex = 0; !done; displayIndex++) {
                                    var refreshRate = SystemProperties.getRefreshRate(displayIndex);
                                    if (refreshRate === 0) {
                                        // Exceeded max count of displays
                                        done = true;
                                        break;
                                    }

                                    addRefreshRateOrdered(fpsListModel, refreshRate, qsTr("%1 FPS").arg(refreshRate), false);
                                }

                                var saved_fps = StreamingPreferences.fps;
                                var found = false;
                                for (var i = 0; i < model.count; i++) {
                                    var el_fps = parseInt(model.get(i).video_fps);

                                    // Look for a matching frame rate
                                    if (saved_fps === el_fps) {
                                        currentIndex = i;
                                        found = true;
                                        break;
                                    }
                                }

                                // If we didn't find one, add a custom frame rate for the current value
                                if (!found) {
                                    currentIndex = addRefreshRateOrdered(model, saved_fps, qsTr("Custom (%1 FPS)").arg(saved_fps), true);
                                } else {
                                    addRefreshRateOrdered(model, "", qsTr("Custom"), true);
                                }

                                recalculateWidth();

                                lastIndexValue = currentIndex;
                            }

                            // ignore setting the index at first, and actually set it when the component is loaded
                            Component.onCompleted: {
                                reinitialize();
                                languageChanged.connect(reinitialize);
                            }

                            model: ListModel {
                                id: fpsListModel
                                // Other elements may be added at runtime
                                ListElement {
                                    text: qsTr("30 FPS")
                                    video_fps: "30"
                                    is_custom: false
                                }
                                ListElement {
                                    text: qsTr("60 FPS")
                                    video_fps: "60"
                                    is_custom: false
                                }
                            }
                            maximumWidth: parent.width
                            textRole: "text"
                            // ::onActivated must be used, as it only listens for when the index is changed by a human
                            onActivated: {
                                if (model.get(currentIndex).is_custom) {
                                    customFpsDialog.open();
                                } else {
                                    updateBitrateForSelection();
                                }
                            }
                        }
                    }

                    Label {
                        id: bitrateTitle
                        visible: false
                        width: parent.width
                        text: qsTr("Video bitrate:")
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    Label {
                        id: bitrateDesc
                        visible: false
                        width: parent.width
                        text: qsTr("Lower the bitrate on slower connections. Raise the bitrate to increase image quality.")
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }

                    SettingsRow {
                        title: qsTr("Video bitrate")
                        controlWidth: 660
                        minimumControlWidth: 460
                        controlWidthRatio: 0.68
                        description: qsTr("Balance image quality and network usage.")
                        glyph: "e9d9"
                        BitrateEditor {
                            width: parent.width
                            valueKbps: StreamingPreferences.bitrateKbps
                            maximumKbps: StreamingPreferences.unlockBitrate ? 500000 : 150000
                            canReset: valueKbps !== StreamingPreferences.getDefaultBitrate(StreamingPreferences.width, StreamingPreferences.height, StreamingPreferences.fps, StreamingPreferences.enableYUV444)
                            onEdited: function (kbps) {
                                StreamingPreferences.autoAdjustBitrate = false;
                                StreamingPreferences.bitrateKbps = kbps;
                            }
                            onResetRequested: {
                                StreamingPreferences.autoAdjustBitrate = true;
                                StreamingPreferences.bitrateKbps = StreamingPreferences.getDefaultBitrate(StreamingPreferences.width, StreamingPreferences.height, StreamingPreferences.fps, StreamingPreferences.enableYUV444);
                            }
                        }
                    }

                    Label {
                        id: windowModeTitle
                        visible: false
                        width: parent.width
                        text: qsTr("Display mode")
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    SettingsRow {
                        glyph: "e737"
                        title: qsTr("Display mode")
                        visible: SystemProperties.hasDesktopEnvironment && matchesSearch
                        description: ""
                        AutoResizingComboBox {
                            width: parent.width
                            id: windowModeComboBox
                            function createModel() {
                                var model = Qt.createQmlObject('import QtQuick 2.0; ListModel {}', parent, '');

                                model.append({
                                    text: qsTr("Fullscreen"),
                                    val: StreamingPreferences.WM_FULLSCREEN
                                });

                                model.append({
                                    text: qsTr("Borderless windowed"),
                                    val: StreamingPreferences.WM_FULLSCREEN_DESKTOP
                                });

                                model.append({
                                    text: qsTr("Windowed"),
                                    val: StreamingPreferences.WM_WINDOWED
                                });

                                // Set the recommended option based on the OS
                                for (var i = 0; i < model.count; i++) {
                                    var thisWm = model.get(i).val;
                                    if (thisWm === StreamingPreferences.recommendedFullScreenMode) {
                                        model.get(i).text += " " + qsTr("(Recommended)");
                                        model.move(i, 0, 1);
                                        break;
                                    }
                                }

                                return model;
                            }

                            // This is used on initialization and upon retranslation
                            function reinitialize() {
                                if (!visible) {
                                    // Do nothing if the control won't even be visible
                                    return;
                                }

                                model = createModel();
                                currentIndex = 0;

                                // Set the current value based on the saved preferences
                                var savedWm = StreamingPreferences.windowMode;
                                for (var i = 0; i < model.count; i++) {
                                    var thisWm = model.get(i).val;
                                    if (savedWm === thisWm) {
                                        currentIndex = i;
                                        break;
                                    }
                                }

                                activated(currentIndex);
                            }

                            Component.onCompleted: {
                                reinitialize();
                                languageChanged.connect(reinitialize);
                            }
                            visible: SystemProperties.hasDesktopEnvironment
                            enabled: !SystemProperties.rendererAlwaysFullScreen
                            hoverEnabled: true
                            textRole: "text"
                            onActivated: {
                                StreamingPreferences.windowMode = model.get(currentIndex).val;
                            }

                            ToolTip.delay: 1000
                            ToolTip.timeout: 5000
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Fullscreen generally provides the best performance, but borderless windowed may work better with features like macOS Spaces, Alt+Tab, screenshot tools, on-screen overlays, etc.")
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e895"
                        id: vsyncCheck
                        hoverEnabled: true
                        text: qsTr("V-Sync")
                        font.pixelSize: 14
                        checked: StreamingPreferences.enableVsync
                        onCheckedChanged: {
                            StreamingPreferences.enableVsync = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Disabling V-Sync allows sub-frame rendering latency, but it can display visible tearing")
                    }
                    SettingsCheckBox {
                        glyph: "e768"
                        id: framePacingCheck
                        hoverEnabled: true
                        text: qsTr("Frame pacing")
                        font.pixelSize: 14
                        enabled: StreamingPreferences.enableVsync
                        checked: StreamingPreferences.enableVsync && StreamingPreferences.framePacing
                        onCheckedChanged: {
                            StreamingPreferences.framePacing = checked;
                        }
                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Frame pacing reduces micro-stutter by delaying frames that come in too early")
                    }

                    SettingsCheckBox {
                        glyph: "e793"
                        id: enableHdr
                        width: parent.width
                        text: qsTr("Enable HDR")
                        font.pixelSize: 14

                        enabled: SystemProperties.supportsHdr
                        checked: enabled && StreamingPreferences.enableHdr
                        onCheckedChanged: {
                            StreamingPreferences.enableHdr = checked;
                        }

                        // Updating StreamingPreferences.videoCodecConfig is handled above

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: enabled ? qsTr("The stream will be HDR-capable, but some games may require an HDR monitor on your host PC to enable HDR mode.") : qsTr("HDR streaming is not supported on this PC.")
                    }
                }
            }
            SettingsSection {
                id: advancedSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 0 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Encoding and decoding")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    Label {
                        id: resVDSTitle
                        visible: false
                        width: parent.width
                        text: qsTr("Video decoder")
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    SettingsRow {
                        title: qsTr("Video decoder")
                        description: ""
                        glyph: "e714"
                        AutoResizingComboBox {
                            width: parent.width
                            id: decoderComboBox
                            // ignore setting the index at first, and actually set it when the component is loaded
                            Component.onCompleted: {
                                var saved_vds = StreamingPreferences.videoDecoderSelection;
                                currentIndex = 0;
                                for (var i = 0; i < decoderListModel.count; i++) {
                                    var el_vds = decoderListModel.get(i).val;
                                    if (saved_vds === el_vds) {
                                        currentIndex = i;
                                        break;
                                    }
                                }
                                activated(currentIndex);
                            }
                            textRole: "text"
                            model: ListModel {
                                id: decoderListModel
                                ListElement {
                                    text: qsTr("Automatic (Recommended)")
                                    val: StreamingPreferences.VDS_AUTO
                                }
                                ListElement {
                                    text: qsTr("Force software decoding")
                                    val: StreamingPreferences.VDS_FORCE_SOFTWARE
                                }
                                ListElement {
                                    text: qsTr("Force hardware decoding")
                                    val: StreamingPreferences.VDS_FORCE_HARDWARE
                                }
                            }
                            // ::onActivated must be used, as it only listens for when the index is changed by a human
                            onActivated: {
                                if (enabled) {
                                    StreamingPreferences.videoDecoderSelection = decoderListModel.get(currentIndex).val;
                                }
                            }
                        }
                    }

                    Label {
                        id: resVCCTitle
                        visible: false
                        width: parent.width
                        text: qsTr("Video codec")
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    SettingsRow {
                        title: qsTr("Video codec")
                        description: ""
                        glyph: "e8a5"
                        AutoResizingComboBox {
                            width: parent.width
                            id: codecComboBox
                            // ignore setting the index at first, and actually set it when the component is loaded
                            Component.onCompleted: {
                                var saved_vcc = StreamingPreferences.videoCodecConfig;

                                // Default to Automatic (relevant if HDR is enabled,
                                // where we will match none of the codecs in the list)
                                currentIndex = 0;

                                for (var i = 0; i < codecListModel.count; i++) {
                                    var el_vcc = codecListModel.get(i).val;
                                    if (saved_vcc === el_vcc) {
                                        currentIndex = i;
                                        break;
                                    }
                                }

                                activated(currentIndex);
                            }
                            textRole: "text"
                            model: ListModel {
                                id: codecListModel
                                ListElement {
                                    text: qsTr("Automatic (Recommended)")
                                    val: StreamingPreferences.VCC_AUTO
                                }
                                ListElement {
                                    text: qsTr("H.264")
                                    val: StreamingPreferences.VCC_FORCE_H264
                                }
                                ListElement {
                                    text: qsTr("HEVC (H.265)")
                                    val: StreamingPreferences.VCC_FORCE_HEVC
                                }
                                ListElement {
                                    text: qsTr("AV1")
                                    val: StreamingPreferences.VCC_FORCE_AV1
                                }
                            }
                            // ::onActivated must be used, as it only listens for when the index is changed by a human
                            onActivated: {
                                if (enabled) {
                                    StreamingPreferences.videoCodecConfig = codecListModel.get(currentIndex).val;
                                }
                            }
                        }
                    }

                    Label {
                        id: rendererTitle
                        visible: false
                        width: parent.width
                        text: qsTr("Renderer")
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    SettingsRow {
                        title: qsTr("Renderer")
                        visible: SystemProperties.isDarwin && matchesSearch
                        description: ""
                        glyph: "e790"
                        AutoResizingComboBox {
                            width: parent.width
                            id: rendererComboBox
                            // ignore setting the index at first, and actually set it when the component is loaded
                            Component.onCompleted: {
                                var saved_rs = StreamingPreferences.rendererSelection;

                                // Default to Automatic
                                currentIndex = 0;

                                for (var i = 0; i < rendererListModel.count; i++) {
                                    var el_rs = rendererListModel.get(i).val;
                                    if (saved_rs === el_rs) {
                                        currentIndex = i;
                                        break;
                                    }
                                }

                                activated(currentIndex);
                            }
                            visible: SystemProperties.isDarwin
                            textRole: "text"
                            model: ListModel {
                                id: rendererListModel
                                ListElement {
                                    text: qsTr("Automatic (Recommended)")
                                    val: StreamingPreferences.RS_AUTO
                                }
                                ListElement {
                                    text: "Vulkan"
                                    val: StreamingPreferences.RS_VULKAN
                                }
                                ListElement {
                                    text: "Metal"
                                    val: StreamingPreferences.RS_METAL
                                }
                                ListElement {
                                    text: "AVSampleBufferDisplayLayer"
                                    val: StreamingPreferences.RS_AVSBDL
                                }
                            }
                            // ::onActivated must be used, as it only listens for when the index is changed by a human
                            onActivated: {
                                StreamingPreferences.rendererSelection = rendererListModel.get(currentIndex).val;
                            }
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e790"
                        id: enableYUV444
                        width: parent.width
                        text: qsTr("Enable YUV 4:4:4")
                        font.pixelSize: 14

                        checked: StreamingPreferences.enableYUV444
                        onCheckedChanged: {
                            // This is called on init, so only reset to default bitrate when checked state changes.
                            if (StreamingPreferences.enableYUV444 != checked) {
                                StreamingPreferences.enableYUV444 = checked;
                                if (StreamingPreferences.autoAdjustBitrate) {
                                    StreamingPreferences.bitrateKbps = StreamingPreferences.getDefaultBitrate(StreamingPreferences.width, StreamingPreferences.height, StreamingPreferences.fps, StreamingPreferences.enableYUV444);
                                }
                            }
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: enabled ? qsTr("Good for streaming desktop and text-heavy games, but not recommended for fast-paced games.") : qsTr("YUV 4:4:4 is not supported on this PC.")
                    }

                    SettingsCheckBox {
                        glyph: "e785"
                        id: unlockBitrate
                        width: parent.width
                        text: qsTr("Unlock bitrate limit (Experimental)")
                        font.pixelSize: 14

                        checked: StreamingPreferences.unlockBitrate
                        onCheckedChanged: {
                            StreamingPreferences.unlockBitrate = checked;
                            StreamingPreferences.bitrateKbps = Math.min(StreamingPreferences.bitrateKbps, StreamingPreferences.unlockBitrate ? 500000 : 150000);
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("This unlocks extremely high video bitrates for use with Sunshine hosts. It should only be used when streaming over an Ethernet LAN connection.")
                    }
                }
            }
            SettingsSection {
                id: audioSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 1 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Audio")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    Label {
                        id: resAudioTitle
                        visible: false
                        width: parent.width
                        text: qsTr("Audio configuration")
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    SettingsRow {
                        title: qsTr("Audio configuration")
                        description: ""
                        glyph: "e767"
                        AutoResizingComboBox {
                            width: parent.width
                            id: audioComboBox
                            // ignore setting the index at first, and actually set it when the component is loaded
                            Component.onCompleted: {
                                var saved_audio = StreamingPreferences.audioConfig;
                                currentIndex = 0;
                                for (var i = 0; i < audioListModel.count; i++) {
                                    var el_audio = audioListModel.get(i).val;
                                    if (saved_audio === el_audio) {
                                        currentIndex = i;
                                        break;
                                    }
                                }
                                activated(currentIndex);
                            }
                            textRole: "text"
                            model: ListModel {
                                id: audioListModel
                                ListElement {
                                    text: qsTr("Stereo")
                                    val: StreamingPreferences.AC_STEREO
                                }
                                ListElement {
                                    text: qsTr("5.1 surround sound")
                                    val: StreamingPreferences.AC_51_SURROUND
                                }
                                ListElement {
                                    text: qsTr("7.1 surround sound")
                                    val: StreamingPreferences.AC_71_SURROUND
                                }
                            }
                            // ::onActivated must be used, as it only listens for when the index is changed by a human
                            onActivated: {
                                StreamingPreferences.audioConfig = audioListModel.get(currentIndex).val;
                            }
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e74f"
                        id: audioPcCheck
                        width: parent.width
                        text: qsTr("Mute host PC speakers while streaming")
                        font.pixelSize: 14
                        checked: !StreamingPreferences.playAudioOnHost
                        onCheckedChanged: {
                            StreamingPreferences.playAudioOnHost = !checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("You must restart any game currently in progress for this setting to take effect")
                    }

                    SettingsCheckBox {
                        glyph: "e74f"
                        id: muteOnFocusLossCheck
                        width: parent.width
                        text: qsTr("Mute audio stream when Moonlight is not the active window")
                        font.pixelSize: 14
                        visible: SystemProperties.hasDesktopEnvironment
                        checked: StreamingPreferences.muteOnFocusLoss
                        onCheckedChanged: {
                            StreamingPreferences.muteOnFocusLoss = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Mutes Moonlight's audio when you Alt+Tab out of the stream or click on a different window.")
                    }
                }
            }
            SettingsSection {
                id: mouseSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 2 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Mouse")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    SettingsCheckBox {
                        glyph: "e962"
                        id: absoluteMouseCheck
                        hoverEnabled: true
                        width: parent.width
                        text: qsTr("Optimize mouse for remote desktop instead of games")
                        font.pixelSize: 14
                        checked: StreamingPreferences.absoluteMouseMode
                        onCheckedChanged: {
                            StreamingPreferences.absoluteMouseMode = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 10000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("This enables seamless mouse control without capturing the client's mouse cursor. If the host supports native cursor streaming, Moonlight will draw the host cursor locally for lower cursor latency.") + " " + qsTr("You can toggle this while streaming using Ctrl+Alt+Shift+M.") + "\n\n" + qsTr("NOTE: Due to a bug in GeForce Experience, this option may not work properly if your host PC has multiple monitors.")
                    }

                    SettingsCheckBox {
                        glyph: "ed1a"
                        id: hideCursorOnStreamStartCheck
                        hoverEnabled: true
                        width: parent.width
                        text: qsTr("Hide the mouse cursor when streaming starts")
                        font.pixelSize: 14
                        enabled: absoluteMouseCheck.checked
                        checked: StreamingPreferences.hideCursorOnStreamStart
                        onCheckedChanged: {
                            StreamingPreferences.hideCursorOnStreamStart = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 10000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("This applies to remote desktop mouse mode. You can still show or hide the cursor during a session using Ctrl+Alt+Shift+C.")
                    }

                    SettingsCheckBox {
                        glyph: "e8ab"
                        id: swapMouseButtonsCheck
                        hoverEnabled: true
                        width: parent.width
                        text: qsTr("Swap left and right mouse buttons")
                        font.pixelSize: 14
                        checked: StreamingPreferences.swapMouseButtons
                        onCheckedChanged: {
                            StreamingPreferences.swapMouseButtons = checked;
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e8cb"
                        id: reverseScrollButtonsCheck
                        hoverEnabled: true
                        width: parent.width
                        text: qsTr("Reverse mouse scrolling direction")
                        font.pixelSize: 14
                        checked: StreamingPreferences.reverseScrollDirection
                        onCheckedChanged: {
                            StreamingPreferences.reverseScrollDirection = checked;
                        }
                    }
                }
            }
            SettingsSection {
                id: keyboardSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 2 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Keyboard")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    SettingsRow {
                        glyph: "e765"
                        title: qsTr("Capture system keyboard shortcuts")
                        description: qsTr("This enables the capture of system-wide keyboard shortcuts like Alt+Tab that would normally be handled by the client OS while streaming.")
                        RowLayout {
                            width: parent.width
                            spacing: 16
                            AutoResizingComboBox {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                maximumWidth: parent.width - captureSysKeysCheck.implicitWidth - parent.spacing
                                // ignore setting the index at first, and actually set it when the component is loaded
                                Component.onCompleted: {
                                    if (!visible) {
                                        // Do nothing if the control won't even be visible
                                        return;
                                    }

                                    var saved_syskeysmode = StreamingPreferences.captureSysKeysMode;
                                    currentIndex = 0;
                                    for (var i = 0; i < captureSysKeysModeListModel.count; i++) {
                                        var el_syskeysmode = captureSysKeysModeListModel.get(i).val;
                                        if (saved_syskeysmode === el_syskeysmode) {
                                            currentIndex = i;
                                            break;
                                        }
                                    }

                                    activated(currentIndex);
                                }

                                enabled: captureSysKeysCheck.checked && captureSysKeysCheck.enabled
                                textRole: "text"
                                model: ListModel {
                                    id: captureSysKeysModeListModel
                                    ListElement {
                                        text: qsTr("in fullscreen")
                                        val: StreamingPreferences.CSK_FULLSCREEN
                                    }
                                    ListElement {
                                        text: qsTr("always")
                                        val: StreamingPreferences.CSK_ALWAYS
                                    }
                                }

                                function updatePref() {
                                    if (!enabled) {
                                        StreamingPreferences.captureSysKeysMode = StreamingPreferences.CSK_OFF;
                                    } else {
                                        StreamingPreferences.captureSysKeysMode = captureSysKeysModeListModel.get(currentIndex).val;
                                    }
                                }

                                // ::onActivated must be used, as it only listens for when the index is changed by a human
                                onActivated: {
                                    updatePref();
                                }

                                // This handles transition of the checkbox state
                                onEnabledChanged: {
                                    updatePref();
                                }
                            }
                            Switch {
                                id: captureSysKeysCheck
                                enabled: SystemProperties.hasDesktopEnvironment
                                checked: StreamingPreferences.captureSysKeysMode !== StreamingPreferences.CSK_OFF || !SystemProperties.hasDesktopEnvironment
                                Accessible.name: qsTr("Capture system keyboard shortcuts")
                                ToolTip.delay: 1000
                                ToolTip.timeout: 10000
                                ToolTip.visible: hovered
                                ToolTip.text: qsTr("NOTE: Certain keyboard shortcuts like Ctrl+Alt+Del on Windows cannot be intercepted by any application, including Moonlight.")
                            }
                        }
                    }
                }
            }
            SettingsSection {
                id: inputSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 2 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Touchscreen and touchpad")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    SettingsCheckBox {
                        glyph: "e7c9"
                        id: absoluteTouchCheck
                        hoverEnabled: true
                        width: parent.width
                        text: qsTr("Use touchscreen as a virtual trackpad")
                        font.pixelSize: 14
                        checked: !StreamingPreferences.absoluteTouchMode
                        onCheckedChanged: {
                            StreamingPreferences.absoluteTouchMode = !checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("When checked, the touchscreen acts like a trackpad. When unchecked, the touchscreen will directly control the mouse pointer.")
                    }

                    SettingsCheckBox {
                        glyph: "e7c9"
                        id: touchpadGesturesCheck
                        hoverEnabled: true
                        width: parent.width
                        visible: SystemProperties.isRunningWindows
                        text: qsTr("Forward two-finger touchpad gestures")
                        font.pixelSize: 14
                        checked: StreamingPreferences.enableTouchpadGestures
                        onCheckedChanged: {
                            StreamingPreferences.enableTouchpadGestures = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 10000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Forward two-finger scrolling and pinch gestures to the host.")
                    }

                    Label {
                        visible: SystemProperties.isRunningWindows
                        text: qsTr("Capture touchpad gestures")
                        font.pixelSize: 14
                    }

                    SettingsCheckBox {
                        glyph: "e7c9"
                        id: captureThreeFingerCheck
                        visible: SystemProperties.isRunningWindows
                        width: parent.width
                        hoverEnabled: true
                        text: qsTr("Capture three-finger gestures")
                        font.pixelSize: 14
                        checked: (StreamingPreferences.touchpadCaptureMode & StreamingPreferences.TPC_THREE) !== 0
                        onClicked: {
                            StreamingPreferences.touchpadCaptureMode = checked ? StreamingPreferences.touchpadCaptureMode | StreamingPreferences.TPC_THREE : StreamingPreferences.touchpadCaptureMode & ~StreamingPreferences.TPC_THREE;
                        }
                        ToolTip.delay: 1000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Capture the selected gestures while mouse capture is active, independently of system keyboard shortcuts. Other gestures stay on this PC.")
                    }

                    SettingsCheckBox {
                        glyph: "e7c9"
                        id: captureFourFingerCheck
                        visible: SystemProperties.isRunningWindows
                        width: parent.width
                        hoverEnabled: true
                        text: qsTr("Capture four-finger gestures")
                        font.pixelSize: 14
                        checked: (StreamingPreferences.touchpadCaptureMode & StreamingPreferences.TPC_FOUR) !== 0
                        onClicked: {
                            StreamingPreferences.touchpadCaptureMode = checked ? StreamingPreferences.touchpadCaptureMode | StreamingPreferences.TPC_FOUR : StreamingPreferences.touchpadCaptureMode & ~StreamingPreferences.TPC_FOUR;
                        }
                        ToolTip.delay: 1000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Capture the selected gestures while mouse capture is active, independently of system keyboard shortcuts. Other gestures stay on this PC.")
                    }
                }
            }
            SettingsSection {
                id: gamepadSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 3 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Gamepad")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    SettingsCheckBox {
                        glyph: "e8ab"
                        id: swapFaceButtonsCheck
                        width: parent.width
                        text: qsTr("Swap A/B and X/Y gamepad buttons")
                        font.pixelSize: 14
                        checked: StreamingPreferences.swapFaceButtons
                        onCheckedChanged: {
                            StreamingPreferences.swapFaceButtons = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("This switches gamepads into a Nintendo-style button layout")
                    }

                    SettingsCheckBox {
                        glyph: "e7fc"
                        id: singleControllerCheck
                        width: parent.width
                        text: qsTr("Force gamepad #1 always connected")
                        font.pixelSize: 14
                        checked: !StreamingPreferences.multiController
                        onCheckedChanged: {
                            StreamingPreferences.multiController = !checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Forces a single gamepad to always stay connected to the host, even if no gamepads are actually connected to this PC.") + " " + qsTr("Only enable this option when streaming a game that doesn't support gamepads being connected after startup.")
                    }

                    SettingsCheckBox {
                        glyph: "e962"
                        id: gamepadMouseCheck
                        hoverEnabled: true
                        width: parent.width
                        text: qsTr("Enable mouse control with gamepads by holding the 'Start' button")
                        font.pixelSize: 14
                        checked: StreamingPreferences.gamepadMouse
                        onCheckedChanged: {
                            StreamingPreferences.gamepadMouse = checked;
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e7fc"
                        id: backgroundGamepadCheck
                        width: parent.width
                        text: qsTr("Process gamepad input when Moonlight is in the background")
                        font.pixelSize: 14
                        visible: SystemProperties.hasDesktopEnvironment
                        checked: StreamingPreferences.backgroundGamepad
                        onCheckedChanged: {
                            StreamingPreferences.backgroundGamepad = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Allows Moonlight to capture gamepad inputs even if it's not the current window in focus")
                    }
                }
            }
            SettingsSection {
                id: clipboardSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 4 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Clipboard and files")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    SettingsCheckBox {
                        glyph: "e77f"
                        id: clipboardSyncCheck
                        hoverEnabled: true
                        width: parent.width
                        text: qsTr("Sync clipboard")
                        font.pixelSize: 14
                        checked: StreamingPreferences.enableClipboardSync
                        onCheckedChanged: {
                            StreamingPreferences.enableClipboardSync = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 10000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Synchronizes text, images, files, and folders with Sunshine while streaming.")
                    }
                }
            }
            SettingsSection {
                id: hostSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 5 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Host behavior")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    SettingsCheckBox {
                        glyph: "e713"
                        id: optimizeGameSettingsCheck
                        width: parent.width
                        text: qsTr("Optimize game settings for streaming")
                        font.pixelSize: 14
                        checked: StreamingPreferences.gameOptimizations
                        onCheckedChanged: {
                            StreamingPreferences.gameOptimizations = checked;
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e8bb"
                        id: quitAppAfter
                        width: parent.width
                        text: qsTr("Quit app on host PC after ending stream")
                        font.pixelSize: 14
                        checked: StreamingPreferences.quitAppAfter
                        onCheckedChanged: {
                            StreamingPreferences.quitAppAfter = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("This will close the app or game you are streaming when you end your stream. You will lose any unsaved progress!")
                    }
                }
            }
            SettingsSection {
                id: connectionSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 5 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Connection and reconnection")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    SettingsCheckBox {
                        glyph: "e706"
                        id: keepAwakeCheck
                        width: parent.width
                        text: qsTr("Keep the display awake while streaming")
                        font.pixelSize: 14
                        checked: StreamingPreferences.keepAwake
                        onCheckedChanged: {
                            StreamingPreferences.keepAwake = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Prevents the screensaver from starting or the display from going to sleep while streaming.")
                    }

                    SettingsCheckBox {
                        glyph: "e72c"
                        id: autoReconnectAfterResumeCheck
                        width: parent.width
                        text: qsTr("Reconnect automatically after sleep or resume")
                        font.pixelSize: 14
                        checked: StreamingPreferences.autoReconnectAfterResume
                        onCheckedChanged: {
                            StreamingPreferences.autoReconnectAfterResume = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Restarts the streaming session automatically if the client wakes from sleep or the main loop is suspended long enough to disconnect.")
                    }

                    SettingsCheckBox {
                        glyph: "e968"
                        id: enableMdns
                        width: parent.width
                        text: qsTr("Automatically find PCs on the local network (Recommended)")
                        font.pixelSize: 14
                        checked: StreamingPreferences.enableMdns
                        onCheckedChanged: {
                            // This is called on init, so only do the work if we've
                            // actually changed the value.
                            if (StreamingPreferences.enableMdns != checked) {
                                StreamingPreferences.enableMdns = checked;

                                // Restart polling so the mDNS change takes effect
                                if (window.pollingActive) {
                                    ComputerManager.stopPollingAsync();
                                    ComputerManager.startPolling();
                                }
                            }
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e730"
                        id: detectNetworkBlocking
                        width: parent.width
                        text: qsTr("Automatically detect blocked connections (Recommended)")
                        font.pixelSize: 14
                        checked: StreamingPreferences.detectNetworkBlocking
                        onCheckedChanged: {
                            StreamingPreferences.detectNetworkBlocking = checked;
                        }
                    }
                }
            }
            SettingsSection {
                id: uiSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 6 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Appearance and language")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    SettingsRow {
                        title: qsTr("Color theme")
                        glyph: "e771"
                        DesktopComboBox {
                            width: parent.width
                            model: [qsTr("Use system setting"), qsTr("Light"), qsTr("Dark")]
                            currentIndex: DesktopUi.themeMode
                            onActivated: DesktopUi.themeMode = currentIndex
                        }
                    }

                    Label {
                        id: languageTitle
                        visible: false
                        width: parent.width
                        text: qsTr("Language")
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    SettingsRow {
                        title: qsTr("Language")
                        glyph: "e8c1"
                        AutoResizingComboBox {
                            width: parent.width
                            id: languageComboBox
                            // ignore setting the index at first, and actually set it when the component is loaded
                            Component.onCompleted: {
                                var saved_language = StreamingPreferences.language;
                                currentIndex = 0;
                                for (var i = 0; i < languageListModel.count; i++) {
                                    var el_language = languageListModel.get(i).val;
                                    if (saved_language === el_language) {
                                        currentIndex = i;
                                        break;
                                    }
                                }

                                activated(currentIndex);
                            }
                            textRole: "text"
                            model: ListModel {
                                id: languageListModel
                                ListElement {
                                    text: qsTr("Automatic")
                                    val: StreamingPreferences.LANG_AUTO
                                }
                                ListElement {
                                    text: "Deutsch" // German
                                    val: StreamingPreferences.LANG_DE
                                }
                                ListElement {
                                    text: "English"
                                    val: StreamingPreferences.LANG_EN
                                }
                                ListElement {
                                    text: "Français" // French
                                    val: StreamingPreferences.LANG_FR
                                }
                                ListElement {
                                    text: "简体中文" // Simplified Chinese
                                    val: StreamingPreferences.LANG_ZH_CN
                                }
                                ListElement {
                                    text: "Norwegian Bokmål"
                                    val: StreamingPreferences.LANG_NB_NO
                                }
                                ListElement {
                                    text: "русский" // Russian
                                    val: StreamingPreferences.LANG_RU
                                }
                                ListElement {
                                    text: "Español" // Spanish
                                    val: StreamingPreferences.LANG_ES
                                }
                                ListElement {
                                    text: "日本語" // Japanese
                                    val: StreamingPreferences.LANG_JA
                                }
                                ListElement {
                                    text: "Tiếng Việt" // Vietnamese
                                    val: StreamingPreferences.LANG_VI
                                }
                                ListElement {
                                    text: "ภาษาไทย" // Thai
                                    val: StreamingPreferences.LANG_TH
                                }
                                ListElement {
                                    text: "한국어" // Korean
                                    val: StreamingPreferences.LANG_KO
                                }
                                ListElement {
                                    text: "Magyar" // Hungarian
                                    val: StreamingPreferences.LANG_HU
                                }
                                ListElement {
                                    text: "Nederlands" // Dutch
                                    val: StreamingPreferences.LANG_NL
                                }
                                ListElement {
                                    text: "Svenska" // Swedish
                                    val: StreamingPreferences.LANG_SV
                                }
                                ListElement {
                                    text: "Türkçe" // Turkish
                                    val: StreamingPreferences.LANG_TR
                                }
                                /* ListElement {
                                text: "Українська" // Ukrainian
                                val: StreamingPreferences.LANG_UK
                            } */
                                ListElement {
                                    text: "繁體中文" // Traditional Chinese
                                    val: StreamingPreferences.LANG_ZH_TW
                                }
                                ListElement {
                                    text: "Português" // Portuguese
                                    val: StreamingPreferences.LANG_PT
                                }
                                ListElement {
                                    text: "Português do Brasil" // Brazilian Portuguese
                                    val: StreamingPreferences.LANG_PT_BR
                                }
                                ListElement {
                                    text: "Ελληνικά" // Greek
                                    val: StreamingPreferences.LANG_EL
                                }
                                ListElement {
                                    text: "Italiano" // Italian
                                    val: StreamingPreferences.LANG_IT
                                }
                                /* ListElement {
                                text: "हिन्दी, हिंदी" // Hindi
                                val: StreamingPreferences.LANG_HI
                            } */
                                ListElement {
                                    text: "Język polski" // Polish
                                    val: StreamingPreferences.LANG_PL
                                }
                                ListElement {
                                    text: "Čeština" // Czech
                                    val: StreamingPreferences.LANG_CS
                                }
                                /* ListElement {
                                text: "עִבְרִית" // Hebrew
                                val: StreamingPreferences.LANG_HE
                            } */
                                /* ListElement {
                                text: "کرمانجیی خواروو" // Central Kurdish
                                val: StreamingPreferences.LANG_CKB
                            } */
                                /* ListElement {
                                text: "Lietuvių kalba" // Lithuanian
                                val: StreamingPreferences.LANG_LT
                            } */
                                /* ListElement {
                                text: "Eesti" // Estonian
                                val: StreamingPreferences.LANG_ET
                            } */
                                ListElement {
                                    text: "Български" // Bulgarian
                                    val: StreamingPreferences.LANG_BG
                                }
                                /* ListElement {
                                text: "Esperanto"
                                val: StreamingPreferences.LANG_EO
                            } */
                                ListElement {
                                    text: "தமிழ்" // Tamil
                                    val: StreamingPreferences.LANG_TA
                                }
                            }
                            // ::onActivated must be used, as it only listens for when the index is changed by a human
                            onActivated: {
                                // Retranslating is expensive, so only do it if the language actually changed
                                var new_language = languageListModel.get(currentIndex).val;
                                if (StreamingPreferences.language !== new_language) {
                                    popup.close();
                                    StreamingPreferences.language = languageListModel.get(currentIndex).val;
                                    StreamingPreferences.save();
                                    if (!StreamingPreferences.retranslate()) {
                                        ToolTip.show(qsTr("You must restart Moonlight for this change to take effect"), 5000);
                                    } else {
                                        // Force the back operation to pop any AppView pages that exist.
                                        // The AppView stops working after retranslate() for some reason.
                                        window.clearOnBack = true;

                                        // Signal other controls to adjust their text
                                        languageChanged();
                                    }
                                }
                            }
                        }
                    }

                    Label {
                        id: uiDisplayModeTitle
                        visible: false
                        width: parent.width
                        text: qsTr("GUI display mode")
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }

                    SettingsRow {
                        title: qsTr("GUI display mode")
                        glyph: "e740"
                        AutoResizingComboBox {
                            width: parent.width
                            id: uiDisplayModeComboBox
                            // ignore setting the index at first, and actually set it when the component is loaded
                            Component.onCompleted: {
                                if (!visible) {
                                    // Do nothing if the control won't even be visible
                                    return;
                                }

                                var saved_uidisplaymode = StreamingPreferences.uiDisplayMode;
                                currentIndex = 0;
                                for (var i = 0; i < uiDisplayModeListModel.count; i++) {
                                    var el_uidisplaymode = uiDisplayModeListModel.get(i).val;
                                    if (saved_uidisplaymode === el_uidisplaymode) {
                                        currentIndex = i;
                                        break;
                                    }
                                }

                                activated(currentIndex);
                            }
                            visible: SystemProperties.hasDesktopEnvironment
                            textRole: "text"
                            model: ListModel {
                                id: uiDisplayModeListModel
                                ListElement {
                                    text: qsTr("Windowed")
                                    val: StreamingPreferences.UI_WINDOWED
                                }
                                ListElement {
                                    text: qsTr("Maximized")
                                    val: StreamingPreferences.UI_MAXIMIZED
                                }
                                ListElement {
                                    text: qsTr("Fullscreen")
                                    val: StreamingPreferences.UI_FULLSCREEN
                                }
                            }
                            // ::onActivated must be used, as it only listens for when the index is changed by a human
                            onActivated: {
                                StreamingPreferences.uiDisplayMode = uiDisplayModeListModel.get(currentIndex).val;
                            }
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e8f2"
                        id: discordPresenceCheck
                        visible: SystemProperties.hasDiscordIntegration
                        width: parent.width
                        text: qsTr("Discord Rich Presence integration")
                        font.pixelSize: 14
                        checked: StreamingPreferences.richPresence
                        onCheckedChanged: {
                            StreamingPreferences.richPresence = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Updates your Discord status to display the name of the game you're streaming.")
                    }
                }
            }
            SettingsSection {
                id: diagnosticsSettingsGroupBox
                width: parent.width
                visible: (settingsPage.currentCategory === 7 || settingsPage.searchText.length > 0) && (!settingsPage.searchText || hasMatchingRows)
                title: qsTr("Diagnostics and advanced input")
                padding: 0
                font.pixelSize: 14
                Column {
                    anchors.fill: parent
                    spacing: 4
                    SettingsCheckBox {
                        glyph: "e945"
                        id: disableAdaptiveInputThrottlingCheck
                        hoverEnabled: true
                        width: parent.width
                        text: qsTr("Disable adaptive input throttling")
                        font.pixelSize: 14
                        checked: StreamingPreferences.disableAdaptiveInputThrottling
                        onCheckedChanged: {
                            StreamingPreferences.disableAdaptiveInputThrottling = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 10000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Prevents ENet from intentionally dropping real-time input events when network latency varies. Packets remain non-retransmitted, but upstream traffic may increase slightly.")
                    }

                    SettingsCheckBox {
                        glyph: "e839"
                        id: connectionWarningsCheck
                        width: parent.width
                        text: qsTr("Show connection quality warnings")
                        font.pixelSize: 14
                        checked: StreamingPreferences.connectionWarnings
                        onCheckedChanged: {
                            StreamingPreferences.connectionWarnings = checked;
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e7ba"
                        id: configurationWarningsCheck
                        width: parent.width
                        text: qsTr("Show configuration warnings")
                        font.pixelSize: 14
                        checked: StreamingPreferences.configurationWarnings
                        onCheckedChanged: {
                            StreamingPreferences.configurationWarnings = checked;
                        }
                    }

                    SettingsCheckBox {
                        glyph: "e9d9"
                        id: showPerformanceOverlay
                        width: parent.width
                        text: qsTr("Show performance stats while streaming")
                        font.pixelSize: 14
                        checked: StreamingPreferences.showPerformanceOverlay
                        onCheckedChanged: {
                            StreamingPreferences.showPerformanceOverlay = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Display real-time stream performance information while streaming.") + "\n\n" + qsTr("You can toggle it at any time while streaming using Ctrl+Alt+Shift+S or Select+L1+R1+X.") + "\n\n" + qsTr("The performance overlay is not supported on Steam Link or Raspberry Pi.")
                    }

                    SettingsCheckBox {
                        glyph: "e8a5"
                        id: enableFileLogging
                        width: parent.width
                        text: qsTr("Enable file logging")
                        font.pixelSize: 14
                        checked: StreamingPreferences.enableFileLogging
                        onCheckedChanged: {
                            StreamingPreferences.enableFileLogging = checked;
                        }

                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Create Moonlight log files for troubleshooting. Leave this off during normal use to avoid extra disk writes.")
                    }
                }
            }
        }
    }
    Window.onActiveFocusItemChanged: {
        var item = Window.activeFocusItem;
        if (!item || !item.visible)
            return;
        var ancestor = item.parent;
        while (ancestor && ancestor !== settingsScroll.contentItem)
            ancestor = ancestor.parent;
        if (!ancestor)
            return;
        var point = item.mapToItem(settingsScroll.contentItem, 0, 0);
        var margin = Math.min(40, settingsScroll.height / 4);
        if (point.y - margin < settingsScroll.contentY) {
            autoScrollAnimation.to = Math.max(point.y - margin, 0);
            autoScrollAnimation.restart();
        } else if (point.y + item.height + margin > settingsScroll.contentY + settingsScroll.height) {
            autoScrollAnimation.to = Math.max(0, Math.min(point.y + item.height + margin - settingsScroll.height, settingsScroll.contentHeight - settingsScroll.height));
            autoScrollAnimation.restart();
        }
    }
}
