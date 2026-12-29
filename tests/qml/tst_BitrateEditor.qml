import QtQuick
import QtQuick.Controls
import QtTest
import "../../app/gui" as Ui

Item {
    width: 500; height: 150
    Ui.BitrateEditor {
        id: editor
        width: 420; anchors.centerIn: parent
        valueKbps: 20000
        onEdited: function(kbps) { valueKbps = kbps }
    }
    SignalSpy { id: edits; target: editor; signalName: "edited" }
    TestCase {
        name: "BitrateEditor"
        when: windowShown
        function init() { editor.maximumKbps = 150000; editor.valueKbps = 20000; edits.clear() }
        function test_initializationDoesNotWriteMinimum() {
            wait(30)
            compare(editor.valueKbps, 20000)
            compare(edits.count, 0)
        }
        function test_programmaticUpdateIsNotAUserEdit() {
            editor.valueKbps = 35000
            editor.maximumKbps = 500000
            wait(10)
            compare(edits.count, 0)
            compare(findChild(editor, "bitrateSlider").value, 35000)
        }
        function test_keyboardUsesHalfMegabitSteps() {
            var slider = findChild(editor, "bitrateSlider")
            slider.forceActiveFocus()
            keyClick(Qt.Key_Right)
            compare(editor.valueKbps, 20500)
            keyClick(Qt.Key_Left)
            compare(editor.valueKbps, 20000)
            compare(edits.count, 2)
        }
        function test_pointerQuantizesAndClamps() {
            var slider = findChild(editor, "bitrateSlider")
            mouseClick(slider, slider.width * 0.7, slider.height / 2)
            verify(edits.count > 0)
            compare(editor.valueKbps % 500, 0)
            verify(editor.valueKbps >= 500 && editor.valueKbps <= 150000)
        }
    }
}
