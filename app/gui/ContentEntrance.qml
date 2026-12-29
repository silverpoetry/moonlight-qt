import QtQuick
import "Motion.js" as Motion

// Reusable for category changes inside a page, where StackView is not involved.
ParallelAnimation {
    id: animation
    property real offset: 0
    property real contentOpacity: 1
    NumberAnimation {
        target: animation
        property: "offset"
        from: Motion.entranceDistance
        to: 0
        duration: Motion.entranceDuration
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        target: animation
        property: "contentOpacity"
        from: 0
        to: 1
        duration: Motion.fadeDuration
        easing.type: Easing.OutCubic
    }
}
