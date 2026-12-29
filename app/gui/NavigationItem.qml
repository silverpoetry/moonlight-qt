import QtQuick 2.15
import QtQuick.Controls 2.15
import MoonlightUi 1.0
import "Motion.js" as Motion

ItemDelegate {
    id: control
    property string glyph: "e770"
    property bool selected: false
    property bool subItem: false
    property bool branchExpanded: false
    property bool showSelectionIndicator: true
    Accessible.selected: selected
    height: 40
    leftPadding: subItem ? 12 : 16
    rightPadding: 12
    font.pixelSize: subItem ? 13 : 14
    font.weight: branchExpanded ? Font.DemiBold : Font.Normal
    contentItem: Row {
        spacing: 14
        FluentIcon { glyph: control.glyph; colorful: true; width: 22; height: width; color: control.palette.text; anchors.verticalCenter: parent.verticalCenter }
        Label { text: control.text; font: control.font; width: control.availableWidth - 36 - (control.branchExpanded ? 24 : 0); elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter }
        FluentIcon { glyph: "e70d"; width: 10; height: 10; visible: control.branchExpanded; color: control.palette.text; anchors.verticalCenter: parent.verticalCenter }
    }
    background: Rectangle {
        radius: 4
        color: control.selected ? (DesktopUi.dark ? "#3b3b3b" : "#e5e5e5") : control.down ? (DesktopUi.dark ? "#303030" : "#e9e9e9") : control.hovered ? (DesktopUi.dark ? "#2c2c2c" : "#eeeeee") : "transparent"
        border.width: control.visualFocus ? 2 : 0
        border.color: control.palette.highlight
        Rectangle { width: 3; height: 18; radius: 1.5; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; color: control.palette.highlight; visible: control.selected && control.showSelectionIndicator }
    }
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
}
