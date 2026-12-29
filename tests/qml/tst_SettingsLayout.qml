import QtQuick
import QtQuick.Controls
import QtTest
import "../../app/gui" as Ui

Item {
    id: settingsPage
    width: 900; height: 600
    property string searchText: ""
    Item {
        id: container
        width: 600; height: 550
        Ui.SettingsRow {
            id: shortRow
            title: "主题"
            glyph: "e771"
            ComboBox { width: parent.width; model: ["跟随系统", "浅色", "深色"] }
        }
        Ui.SettingsCheckBox {
            id: toggle
            y: shortRow.height + 12
            text: "Discord Rich Presence 集成"
            description: "更新你的 Discord 状态，以显示正在游戏的名称。"
            glyph: "e8f2"
        }
        Ui.SettingsRow {
            id: bitrateRow
            y: toggle.y + toggle.height + 12
            title: "视频码率"
            glyph: "e9d9"
            controlWidth: 660
            minimumControlWidth: 460
            controlWidthRatio: 0.68
            Ui.BitrateEditor { width: parent.width }
        }
    }
    TestCase {
        name: "SettingsLayout"
        when: windowShown
        function cleanup() { container.width = 600 }
        function test_shortSettingKeepsSingleRowAtCommonWidths() {
            for (let width of [320, 400, 520, 640, 740]) {
                container.width = width
                wait(0)
                verify(!shortRow.stacked, "short row stacked at " + width)
                let labels = findChild(shortRow, "settingLabels")
                let controls = findChild(shortRow, "settingControls")
                verify(labels.x + labels.width <= controls.x, "text/control overlap")
                verify(controls.width >= 160)
                verify(shortRow.height <= 80)
            }
        }
        function test_switchUsesAvailableLabelSpace() {
            container.width = 800
            let labels = findChild(toggle, "settingLabels")
            verify(labels.width > 600, "toggle reserved a dropdown-sized empty column")
        }
        function test_pointerSweepDoesNotShadeSettingCards() {
            let baseline = toggle.background.color
            mouseMove(toggle, 70, toggle.height / 2)
            wait(30)
            compare(toggle.background.color, baseline)
            mouseMove(shortRow, 70, shortRow.height / 2)
            compare(toggle.background.color, baseline)
        }
        function test_bitrateActionsStayInsideCard() {
            for (let width of [400, 540, 640, 800]) {
                container.width = width
                wait(0)
                let slot = findChild(bitrateRow, "settingControls")
                let action = findChild(bitrateRow, "resetBitrate")
                let point = action.mapToItem(bitrateRow, action.width, 0)
                verify(point.x <= bitrateRow.width - bitrateRow.rightPadding + 1,
                       "recommended action escaped card at " + width + ": right=" + point.x + ", slot=" + slot.width + ", implicit=" + slot.children[0].implicitWidth + ", action=" + action.width)
                verify(slot.childrenRect.width <= slot.width + 1)
                if (width >= 540) {
                    let slider = findChild(bitrateRow, "bitrateSlider")
                    verify(slider.width >= 160, "bitrate slider squeezed to " + slider.width)
                }
            }
        }
    }
}
