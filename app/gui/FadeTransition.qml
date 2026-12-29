import QtQuick
import "Motion.js" as Motion

// Flyouts reveal their contents without animating the menu's layout or height.
Transition {
    id: transition
    property bool entering: true
    NumberAnimation {
        property: "opacity"
        from: transition.entering ? 0 : 1
        to: transition.entering ? 1 : 0
        duration: transition.entering ? Motion.fadeDuration : Motion.exitDuration
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        property: "scale"
        from: transition.entering ? 0.98 : 1
        to: 1
        duration: transition.entering ? Motion.entranceDuration : Motion.exitDuration
        easing.type: Easing.OutCubic
    }
}
