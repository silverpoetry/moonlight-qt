import QtQuick
import "Motion.js" as Motion

// The Windows page-refresh pattern: a small upward entrance, never a full-width slide.
Transition {
    id: transition
    property bool entering: true
    NumberAnimation {
        property: "y"
        from: transition.entering ? Motion.entranceDistance : 0
        to: 0
        duration: transition.entering ? Motion.entranceDuration : Motion.exitDuration
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        property: "opacity"
        from: transition.entering ? 0 : 1
        to: transition.entering ? 1 : 0
        duration: transition.entering ? Motion.fadeDuration : Motion.exitDuration
        easing.type: Easing.OutCubic
    }
}
