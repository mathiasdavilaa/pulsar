import QtQuick
import qs.config

// Default spatial animation: slight overshoot driven by Motion.bounce.
NumberAnimation {
    duration: Motion.move
    easing.type: Appearance.geist ? Easing.OutCubic : Easing.OutBack
    easing.overshoot: Motion.overshoot
}
