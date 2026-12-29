import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import ComputerModel 1.0
import ComputerManager 1.0
import StreamingPreferences 1.0
import SdlGamepadKeyNavigation 1.0

Item {
    id: pcPage
    objectName: qsTr("Computers")
    property ComputerModel computerModel: createModel()
    property var selectedHost: null
    property alias count: allHosts.count
    property alias searchText: hostSearch.text
    function createModel() {
        var model = Qt.createQmlObject('import ComputerModel 1.0; ComputerModel {}', pcPage, '');
        model.initialize(ComputerManager);
        model.pairingCompleted.connect(pairingComplete);
        model.connectionTestCompleted.connect(testConnectionDialog.connectionTestComplete);
        return model;
    }
    StackView.onActivated: {
        ComputerManager.computerAddCompleted.connect(addComplete);
        computerModel.refreshHistory();
    }
    StackView.onDeactivating: ComputerManager.computerAddCompleted.disconnect(addComplete)
    function pairingComplete(error) {
        var wasOpen = pairDialog.visible;
        pairDialog.close();
        if (wasOpen && error !== undefined) {
            errorDialog.text = error;
            errorDialog.helpText = "";
            errorDialog.open();
        }
    }
    function addComplete(success, blocked) {
        if (!success) {
            errorDialog.text = qsTr("Unable to connect to the specified PC.");
            errorDialog.helpText = "";
            errorDialog.open();
        }
    }
    function hostIndex(host) {
        return computerModel.indexForUuid(host.hostUuid);
    }
    function openApps(host, hidden) {
        var index = hostIndex(host);
        if (index < 0)
            return;
        stackView.push("qrc:/gui/AppView.qml", {
            computerIndex: index,
            objectName: host.hostName,
            showGames: true,
            showHiddenGames: hidden || false
        });
    }
    function launch(host) {
        var index = hostIndex(host);
        if (index < 0 || host.unknown)
            return;
        if (!host.online) {
            errorDialog.text = qsTr("This host is offline.");
            errorDialog.helpText = "";
            errorDialog.open();
            return;
        }
        if (!host.supported) {
            errorDialog.text = qsTr("This host version is not supported.");
            errorDialog.open();
            return;
        }
        if (!host.paired) {
            var pin = computerModel.generatePinString();
            computerModel.pairComputer(index, pin);
            pairDialog.pin = pin;
            pairDialog.open();
            return;
        }
        var session = computerModel.createPreferredSession(index);
        if (!session) {
            openApps(host, false);
            return;
        }
        stackView.push("qrc:/gui/StreamSegue.qml", {
            appName: host.preferredName || host.recentName || qsTr("Application"),
            session: session,
            isResume: host.busy
        });
    }
    function showMenu(host) {
        selectedHost = host;
        hostMenu.popup();
    }
    function selectedIndex() {
        return selectedHost ? hostIndex(selectedHost) : -1;
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 20
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Label {
                    text: qsTr("Hosts")
                    font.pixelSize: 28
                    font.weight: Font.DemiBold
                }
                Label {
                    text: qsTr("Connect and continue your streaming session.")
                    opacity: 0.65
                    font.pixelSize: 14
                }
            }
            Item { Layout.fillWidth: true }
            Button {
                text: qsTr("Add host")
                highlighted: true
                icon.source: "image://fluent/e710"
                icon.width: 16
                icon.height: 16
                onClicked: addPcDialog.open()
            }
        }
        RowLayout {
            Layout.fillWidth: true
            TextField {
                id: hostSearch
                visible: false
                placeholderText: qsTr("Search hosts")
                Layout.preferredWidth: Math.min(360, pcPage.width * 0.5)
                selectByMouse: true
                Accessible.name: placeholderText
            }
            Item {
                Layout.fillWidth: true
            }
            Label {
                text: qsTr("%1 online · %2 hosts").arg(computerModel.onlineCount).arg(allHosts.count)
                opacity: 0.65
                font.pixelSize: 12
            }
        }
        Flickable {
            id: hostScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: hostColumn.height
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            Column {
                id: hostColumn
                width: hostScroll.width - 12
                spacing: 12
                Repeater {
                    id: recentHosts
                    model: computerModel
                    HostCard {
                        width: hostColumn.width
                        hostName: model.name
                        hostUuid: model.hostUuid
                        online: model.online
                        paired: model.paired
                        unknown: model.statusUnknown
                        busy: model.busy
                        wakeable: model.wakeable
                        supported: model.serverSupported
                        details: model.details
                        recentName: model.recentName
                        preferredName: model.preferredName
                        featured: true
                        visible: index === computerModel.recentIndex && (!hostSearch.text || hostName.toLowerCase().indexOf(hostSearch.text.toLowerCase()) >= 0)
                        onLaunchRequested: pcPage.launch(this)
                        onAppsRequested: pcPage.openApps(this, false)
                        onWakeRequested: {
                            var i = pcPage.hostIndex(this);
                            if (i >= 0)
                                computerModel.wakeComputer(i);
                        }
                        onMenuRequested: pcPage.showMenu(this)
                    }
                }
                Label {
                    text: qsTr("Other hosts")
                    visible: computerModel.recentIndex >= 0 && allHosts.count > 1
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    topPadding: 8
                }
                Repeater {
                    id: allHosts
                    model: computerModel
                    HostCard {
                        width: hostColumn.width
                        hostName: model.name
                        hostUuid: model.hostUuid
                        online: model.online
                        paired: model.paired
                        unknown: model.statusUnknown
                        busy: model.busy
                        wakeable: model.wakeable
                        supported: model.serverSupported
                        details: model.details
                        recentName: model.recentName
                        preferredName: model.preferredName
                        featured: false
                        visible: index !== computerModel.recentIndex && (!hostSearch.text || hostName.toLowerCase().indexOf(hostSearch.text.toLowerCase()) >= 0)
                        onLaunchRequested: pcPage.launch(this)
                        onAppsRequested: pcPage.openApps(this, false)
                        onWakeRequested: {
                            var i = pcPage.hostIndex(this);
                            if (i >= 0)
                                computerModel.wakeComputer(i);
                        }
                        onMenuRequested: pcPage.showMenu(this)
                    }
                }
                Label {
                    visible: allHosts.count === 0
                    text: qsTr("Add a host to start streaming.")
                    opacity: 0.65
                    padding: 24
                }
            }
        }
    }
    NavigableMenu {
        id: hostMenu
        initiator: pcPage
        MenuItem {
            text: selectedHost ? selectedHost.hostName : ""
            enabled: false
        }
        NavigableMenuItem {
            text: qsTr("View All Apps")
            enabled: selectedHost && selectedHost.online && selectedHost.paired
            onTriggered: openApps(selectedHost, true)
        }
        NavigableMenuItem {
            text: qsTr("Wake PC")
            enabled: selectedHost && selectedHost.wakeable
            onTriggered: {
                var i = selectedIndex();
                if (i >= 0)
                    computerModel.wakeComputer(i);
            }
        }
        MenuSeparator {
            enabled: false
        }
        NavigableMenuItem {
            text: qsTr("View Details")
            onTriggered: {
                showPcDetailsDialog.pcDetails = selectedHost.details;
                showPcDetailsDialog.open();
            }
        }
        NavigableMenuItem {
            text: qsTr("Test Network")
            onTriggered: {
                var i = selectedIndex();
                if (i >= 0) {
                    computerModel.testConnectionForComputer(i);
                    testConnectionDialog.open();
                }
            }
        }
        NavigableMenuItem {
            text: qsTr("Rename PC")
            onTriggered: {
                renamePcDialog.pcUuid = selectedHost.hostUuid;
                renamePcDialog.originalName = selectedHost.hostName;
                renamePcDialog.open();
            }
        }
        MenuSeparator {
            enabled: false
        }
        NavigableMenuItem {
            text: qsTr("Delete PC")
            onTriggered: {
                deletePcDialog.pcUuid = selectedHost.hostUuid;
                deletePcDialog.pcName = selectedHost.hostName;
                deletePcDialog.open();
            }
        }
    }
    ErrorMessageDialog {
        id: errorDialog

        // Using Setup-Guide here instead of Troubleshooting because it's likely that users
        // will arrive here by forgetting to enable GameStream or not forwarding ports.
        helpUrl: "https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide"
    }

    NavigableMessageDialog {
        id: pairDialog
        closePolicy: Popup.CloseOnEscape

        // don't allow edits to the rest of the window while open
        property string pin: "0000"
        text: qsTr("Please enter %1 on your host PC. This dialog will close when pairing is completed.").arg(pin) + "\n\n" + qsTr("If your host PC is running Sunshine, navigate to the Sunshine web UI to enter the PIN.")
        standardButtons: Dialog.Cancel
        onRejected: {
            // FIXME: We should interrupt pairing here
        }
    }

    NavigableMessageDialog {
        id: deletePcDialog
        // don't allow edits to the rest of the window while open
        property string pcUuid: ""
        property string pcName: ""
        text: qsTr("Are you sure you want to remove '%1'?").arg(pcName)
        standardButtons: Dialog.Yes | Dialog.No

        onAccepted: {
            var target = computerModel.indexForUuid(pcUuid);
            if (target >= 0)
                computerModel.deleteComputer(target);
        }
    }

    NavigableMessageDialog {
        id: testConnectionDialog
        closePolicy: Popup.CloseOnEscape
        standardButtons: Dialog.Ok

        onAboutToShow: {
            testConnectionDialog.text = qsTr("Moonlight is testing your network connection to determine if any required ports are blocked.") + "\n\n" + qsTr("This may take a few seconds…");
            showSpinner = true;
        }

        function connectionTestComplete(result, blockedPorts) {
            if (result === -1) {
                text = qsTr("The network test could not be performed because none of Moonlight's connection testing servers were reachable from this PC. Check your Internet connection or try again later.");
                imageSrc = "image://fluent/e7ba";
            } else if (result === 0) {
                text = qsTr("This network does not appear to be blocking Moonlight. If you still have trouble connecting, check your PC's firewall settings.") + "\n\n" + qsTr("If you are trying to stream over the Internet, install the Moonlight Internet Hosting Tool on your gaming PC and run the included Internet Streaming Tester to check your gaming PC's Internet connection.");
                imageSrc = "image://fluent/e73e";
            } else {
                text = qsTr("Your PC's current network connection seems to be blocking Moonlight. Streaming over the Internet may not work while connected to this network.") + "\n\n" + qsTr("The following network ports were blocked:") + "\n";
                text += blockedPorts;
                imageSrc = "image://fluent/e783";
            }

            // Stop showing the spinner and show the image instead
            showSpinner = false;
        }
    }

    NavigableDialog {
        id: renamePcDialog
        property string label: qsTr("Enter the new name for this PC:")
        property string originalName
        property string pcUuid: ""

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
                var target = computerModel.indexForUuid(pcUuid);
                if (target >= 0)
                    computerModel.renameComputer(target, editText.text);
            }
        }

        ColumnLayout {
            Label {
                text: renamePcDialog.label
                font.bold: true
            }

            TextField {
                id: editText
                placeholderText: renamePcDialog.originalName
                Layout.fillWidth: true
                focus: true

                Keys.onReturnPressed: {
                    renamePcDialog.accept();
                }

                Keys.onEnterPressed: {
                    renamePcDialog.accept();
                }
            }
        }
    }

    NavigableMessageDialog {
        id: showPcDetailsDialog
        property string pcDetails: ""
        text: showPcDetailsDialog.pcDetails
        imageSrc: "image://fluent/e946"
        standardButtons: Dialog.Ok
    }
}
