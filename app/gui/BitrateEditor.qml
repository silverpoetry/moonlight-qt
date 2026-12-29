import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: editor
    property int valueKbps: 20000
    property int maximumKbps: 150000
    property bool canReset: true
    signal edited(int kbps)
    signal resetRequested
    spacing: 8
    implicitHeight: 32

    function commit(kbps) {
        var effective = Math.max(500, Math.min(maximumKbps, Math.round(kbps / 500) * 500));
        if (effective !== valueKbps)
            edited(effective);
    }
    Slider {
        id: slider
        objectName: "bitrateSlider"
        Layout.fillWidth: true
        Layout.minimumWidth: 40
        Layout.preferredWidth: 170
        from: 500
        to: editor.maximumKbps
        value: editor.valueKbps
        // Fluent draws a tick for every step. Keep the native continuous track
        // and quantize user edits, without hundreds of overlapping tick marks.
        stepSize: 0
        wheelEnabled: false
        onMoved: editor.commit(value)
        Keys.onLeftPressed: editor.commit(editor.valueKbps - 500)
        Keys.onRightPressed: editor.commit(editor.valueKbps + 500)
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Home) { editor.commit(500); event.accepted = true }
            else if (event.key === Qt.Key_End) { editor.commit(editor.maximumKbps); event.accepted = true }
            else event.accepted = false
        }
        Accessible.name: qsTr("Video bitrate")
    }
    SpinBox {
        objectName: "bitrateNumber"
        Layout.preferredWidth: 128
        from: 1
        to: editor.maximumKbps / 500
        value: Math.round(editor.valueKbps / 500)
        editable: true
        validator: DoubleValidator {
            bottom: 0.5
            top: editor.maximumKbps / 1000
            decimals: 1
            notation: DoubleValidator.StandardNotation
        }
        textFromValue: function (value, locale) {
            return Number(value / 2).toLocaleString(locale, 'f', 1);
        }
        valueFromText: function (text, locale) {
            return Math.round(Number.fromLocaleString(locale, text) * 2);
        }
        onValueModified: editor.commit(value * 500)
        Accessible.name: qsTr("Video bitrate in Mbps")
    }
    Label {
        text: "Mbps"
        font.pixelSize: 12
    }
    ToolButton {
        id: resetAction
        objectName: "resetBitrate"
        Layout.preferredWidth: 100
        Layout.minimumWidth: 100
        Layout.preferredHeight: 32
        leftPadding: 8
        rightPadding: 8
        text: qsTr("Recommended")
        font.pixelSize: 12
        contentItem: Label {
            text: resetAction.text
            font: resetAction.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        enabled: editor.canReset
        Accessible.name: qsTr("Restore recommended bitrate")
        ToolTip.text: qsTr("Restore recommended bitrate")
        ToolTip.visible: hovered
        onClicked: editor.resetRequested()
    }
}
