import QtQuick
import QtQuick.Controls
import QtTest
import "../../app/gui" as Ui

Item {
    width: 800
    height: 600
    Ui.DesktopStackView {
        id: stack
        width: 600
        height: 400
    }
    Component { id: page; Rectangle { color: "white" } }
    Ui.ContentEntrance { id: categoryEntrance }
    Ui.DesktopComboBox {
        id: combo
        x: 40
        y: 420
        width: 260
        model: ["Resolution", "Frame rate", "Video bitrate", "Display mode"]
    }
    TestCase {
        name: "DesktopMotion"
        when: windowShown
        function init() { stack.clear(StackView.Immediate); stack.push(page, {}, StackView.Immediate) }
        function cleanup() { categoryEntrance.stop(); combo.popup.close(); tryCompare(combo.popup, "visible", false, 350); stack.clear(StackView.Immediate) }
        function verifyStationary(item) { compare(item.x, 0); compare(item.y, 0); compare(item.scale, 1) }
        function verifyEntrance(item) {
            compare(item.x, 0)
            verify(item.y > 0 && item.y <= 16, "Incoming page should visibly move a small vertical distance")
            verify(item.opacity < 1, "Incoming page should still be fading in")
            compare(item.scale, 1)
        }
        function test_navigationHasVisibleShortEntranceAndRestoresReusedPages() {
            var first = stack.currentItem
            for (var i = 0; i < 3; ++i) {
                stack.push(page)
                wait(20)
                verifyStationary(first)
                verifyEntrance(stack.currentItem)
                tryCompare(stack, "busy", false, 350)
                verifyStationary(stack.currentItem)
                compare(stack.currentItem.opacity, 1)
                stack.pop()
                wait(20)
                verifyEntrance(first)
                tryCompare(stack, "busy", false, 350)
                verifyStationary(first)
                compare(first.opacity, 1)
            }
            stack.replace(page)
            wait(20)
            verifyEntrance(stack.currentItem)
            tryCompare(stack, "busy", false, 350)
            verifyStationary(stack.currentItem)
            compare(stack.currentItem.opacity, 1)
        }
        function test_dropdownTargetsDoNotMoveDuringOpening() {
            combo.popup.open()
            wait(20)
            var initialHeight = combo.popup.height
            var initialY = combo.popup.y
            verify(initialHeight > 0)
            verify(combo.popup.opacity < 1)
            verify(combo.popup.scale >= 0.98 && combo.popup.scale <= 1)
            tryCompare(combo.popup, "opened", true, 350)
            fuzzyCompare(combo.popup.height, initialHeight, 0.5)
            fuzzyCompare(combo.popup.y, initialY, 0.5)
            compare(combo.popup.scale, 1)
            compare(combo.popup.opacity, 1)
        }
        function test_reversingNavigationRestoresVisiblePage() {
            var first = stack.currentItem
            stack.push(page)
            wait(20)
            stack.pop()
            tryCompare(stack, "busy", false, 350)
            compare(stack.depth, 1)
            compare(stack.currentItem, first)
            verifyStationary(first)
            compare(first.opacity, 1)
        }
        function test_categoryChangesAnimateWithoutAccumulatingOffset() {
            for (var i = 0; i < 3; ++i) {
                categoryEntrance.restart()
                wait(25)
                verify(categoryEntrance.offset > 0 && categoryEntrance.offset <= 16)
                verify(categoryEntrance.contentOpacity > 0 && categoryEntrance.contentOpacity < 1)
            }
            tryCompare(categoryEntrance, "running", false, 350)
            compare(categoryEntrance.offset, 0)
            compare(categoryEntrance.contentOpacity, 1)
        }
    }
}
