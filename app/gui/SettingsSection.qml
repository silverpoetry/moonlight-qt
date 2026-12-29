import QtQuick 2.15
import QtQuick.Controls 2.15

GroupBox {
    id: section
    property bool hasMatchingRows: containsMatch(contentItem)
    function containsMatch(item) {
        if (item.matchesSearch !== undefined)
            return item.matchesSearch;
        for (var i = 0; i < item.children.length; ++i) {
            if (containsMatch(item.children[i]))
                return true;
        }
        return false;
    }
    property bool showHeading: settingsPage.searchText.length > 0 || title !== settingsPage.categories[settingsPage.currentCategory]
    leftPadding: 0
    rightPadding: 0
    bottomPadding: 0
    topPadding: showHeading ? 32 : 0
    leftInset: 0
    rightInset: 0
    topInset: 0
    bottomInset: 0
    background: Item {}
    label: Label {
        visible: section.showHeading
        text: section.title
        font.pixelSize: 14
        font.weight: Font.DemiBold
        color: section.palette.text
        topPadding: 4
    }
}
