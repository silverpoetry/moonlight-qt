import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import MoonlightUi 1.0
import "Motion.js" as Motion

Control {
    id: card
    property string hostName
    property string hostUuid
    property string recentName
    property string preferredName
    property string details
    property bool online: false
    property bool paired: false
    property bool unknown: false
    property bool busy: false
    property bool wakeable: false
    property bool supported: true
    property bool featured: false
    signal launchRequested
    signal appsRequested
    signal wakeRequested
    signal menuRequested
    implicitHeight: featured ? 190 : 112
    padding: 20
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.role: Accessible.Button
    Accessible.name: hostName + ", " + status.text
    Keys.onReturnPressed: launchRequested()
    Keys.onEnterPressed: launchRequested()
    Keys.onMenuPressed: menuRequested()
    background: Rectangle {
        radius: 8
        color: DesktopUi.dark ? (card.featured ? "#2c323b" : card.hovered ? "#323232" : "#2d2d2d") : (card.featured ? "#f1f5fb" : card.hovered ? "#fcfcfc" : "#ffffff")
        Behavior on color { ColorAnimation { duration: Motion.feedbackDuration } }
        border.color: card.visualFocus ? card.palette.highlight : DesktopUi.dark ? "#42464c" : "#e0e3e8"
        border.width: card.visualFocus ? 2 : 1
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function (mouse) {
                if (mouse.button === Qt.RightButton)
                    card.menuRequested();
                else
                    card.launchRequested();
            }
        }
    }
    contentItem: ColumnLayout {
        spacing: 12
        Label {
            visible: card.featured
            text: qsTr("Recent session")
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 20
            Image {
                source: "image://devices/desktop"
                fillMode: Image.PreserveAspectFit
                Layout.preferredWidth: card.featured ? 140 : 64
                Layout.preferredHeight: card.featured ? 104 : 64
                opacity: card.online ? 1 : 0.55
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5
                Label {
                    text: card.hostName
                    font.pixelSize: card.featured ? 20 : 16
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                RowLayout {
                    spacing: 6
                    Rectangle {
                        width: 7
                        height: 7
                        radius: 3.5
                        color: card.unknown ? "#d99d35" : card.online ? "#39b86c" : "#999999"
                    }
                    Label {
                        id: status
                        text: card.unknown ? qsTr("Checking…") : !card.online ? qsTr("Offline") : !card.paired ? qsTr("Not paired") : card.busy ? qsTr("App running") : qsTr("Online")
                        font.pixelSize: 13
                    }
                }
                Label {
                    text: card.recentName ? qsTr("Last used: %1").arg(card.recentName) : card.paired ? qsTr("Paired") : qsTr("Pair to start streaming")
                    font.pixelSize: 12
                    color: DesktopUi.dark ? "#b8bec8" : "#606773"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
            ColumnLayout {
                spacing: 8
                RowLayout {
                    spacing: 8
                    Button {
                        text: card.online ? (!card.paired ? qsTr("Pair") : card.busy || card.preferredName ? qsTr("Continue streaming") : qsTr("Connect")) : qsTr("Wake")
                        highlighted: card.featured && card.online
                        enabled: !card.unknown && (card.online || card.wakeable)
                        icon.source: card.online ? "image://fluent/e768" : "image://fluent/e7e8"
                        icon.width: 16
                        icon.height: 16
                        onClicked: card.online ? card.launchRequested() : card.wakeRequested()
                    }
                    Button {
                        text: qsTr("View apps")
                        visible: !card.featured && card.online && card.paired && card.width > 760
                        icon.source: "image://fluent/e71d"
                        icon.width: 16
                        icon.height: 16
                        onClicked: card.appsRequested()
                    }
                    ToolButton {
                        icon.source: "image://fluent/e712"
                        icon.width: 16
                        icon.height: 16
                        Accessible.name: qsTr("More actions for %1").arg(card.hostName)
                        ToolTip.text: qsTr("More actions")
                        ToolTip.visible: hovered
                        ToolTip.delay: 500
                        onClicked: card.menuRequested()
                    }
                }
                Button {
                    text: qsTr("View apps")
                    flat: true
                    visible: card.featured && card.online && card.paired
                    Layout.alignment: Qt.AlignRight
                    onClicked: card.appsRequested()
                }
            }
        }
    }
}
