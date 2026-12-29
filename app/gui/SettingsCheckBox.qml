import QtQuick 2.15
import QtQuick.Controls 2.15
import MoonlightUi 1.0
import "Motion.js" as Motion

Switch {
    id: control
    property string description: ToolTip.text
    property string glyph: ""
    property bool matchesSearch: !settingsPage.searchText || (text + " " + description).toLowerCase().indexOf(settingsPage.searchText.toLowerCase()) >= 0
    visible: matchesSearch
    width: parent.width
    implicitHeight: Math.max(72, labels.implicitHeight + 28)
    leftPadding: 20
    rightPadding: 20
    topPadding: 14
    bottomPadding: 14
    leftInset: 0
    rightInset: 0
    topInset: 0
    bottomInset: 0
    font.pixelSize: 14
    Binding {
        target: control.indicator
        property: "x"
        value: control.width - control.rightPadding - control.indicator.width
    }
    Binding {
        target: control.indicator
        property: "y"
        value: (control.height - control.indicator.height) / 2
    }
    contentItem: Item {
        FluentIcon {
            glyph: control.glyph
            visible: glyph.length > 0
            anchors.verticalCenter: parent.verticalCenter
        }
        Column {
            id: labels
            objectName: "settingLabels"
            x: control.glyph.length ? 36 : 0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, control.availableWidth - x - control.indicator.width - 24)
            spacing: 5
            Label {
                text: control.text
                width: parent.width
                font.pixelSize: 14
                color: control.palette.text
                wrapMode: Text.WordWrap
            }
            Label {
                text: control.description
                width: parent.width
                visible: text.length > 0
                font.pixelSize: 12
                color: DesktopUi.dark ? "#b8b8b8" : "#666666"
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }
    }
    background: Rectangle {
        radius: 6
        // Keep the settings card steady while the native toggle handles feedback.
        // A whole-row hover fade leaves several rows highlighted during a sweep.
        color: DesktopUi.dark ? "#2d2d2d" : "#ffffff"
        border.width: control.visualFocus ? 2 : 1
        border.color: control.visualFocus ? control.palette.highlight : DesktopUi.dark ? "#3b3b3b" : "#e6e6e6"
    }
}
