import QtQuick 2.15
import QtQuick.Controls 2.15
import MoonlightUi 1.0

Control {
    id: row
    property string title
    property string description
    property string glyph: ""
    property real controlWidth: 240
    property real controlWidthRatio: 0.44
    property real minimumControlWidth: Math.min(controlWidth, 160)
    readonly property real iconSpace: glyph.length ? 36 : 0
    property bool matchesSearch: !settingsPage.searchText || (title + " " + description).toLowerCase().indexOf(settingsPage.searchText.toLowerCase()) >= 0
    default property alias controls: controlSlot.data
    width: parent.width
    visible: matchesSearch
    readonly property bool stacked: availableWidth < iconSpace + Math.min(titleMetrics.advanceWidth, 180) + 20 + minimumControlWidth
    TextMetrics { id: titleMetrics; text: row.title; font.pixelSize: 14 }
    leftPadding: 20
    rightPadding: 20
    topPadding: 14
    bottomPadding: 14
    leftInset: 0
    rightInset: 0
    topInset: 0
    bottomInset: 0
    implicitHeight: stacked ? labelColumn.implicitHeight + controlSlot.height + 44 : Math.max(72, Math.max(labelColumn.implicitHeight, controlSlot.height) + 28)
    background: Rectangle {
        color: DesktopUi.dark ? "#2d2d2d" : "#ffffff"
        radius: 6
        border.color: DesktopUi.dark ? "#3b3b3b" : "#e6e6e6"
    }
    contentItem: Item {
        FluentIcon {
            id: rowIcon
            glyph: row.glyph
            visible: row.glyph.length > 0
            anchors.verticalCenter: row.stacked ? labelColumn.verticalCenter : parent.verticalCenter
        }
        Column {
            id: labelColumn
            objectName: "settingLabels"
            anchors.left: parent.left
            anchors.leftMargin: row.iconSpace
            anchors.right: row.stacked ? parent.right : controlSlot.left
            anchors.rightMargin: row.stacked ? 0 : 24
            anchors.verticalCenter: row.stacked ? undefined : parent.verticalCenter
            anchors.top: row.stacked ? parent.top : undefined
            spacing: 5
            Label {
                text: row.title
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: 14
            }
            Label {
                text: row.description
                width: parent.width
                visible: text.length > 0
                wrapMode: Text.WordWrap
                font.pixelSize: 12
                color: DesktopUi.dark ? "#b8b8b8" : "#666666"
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }
        Item {
            id: controlSlot
            objectName: "settingControls"
            anchors.right: parent.right
            anchors.verticalCenter: row.stacked ? undefined : parent.verticalCenter
            anchors.bottom: row.stacked ? parent.bottom : undefined
            width: row.stacked ? Math.min(row.controlWidth, parent.width) : Math.min(row.controlWidth, Math.max(row.minimumControlWidth, parent.width * row.controlWidthRatio))
            height: childrenRect.height
        }
    }
}
