pragma Singleton

import QtQuick
import Quickshell

// Animation timings (inspired by saneAspect's "Motion" section), scaled by the
// settings: `motionScale` (0.5 fast … 1.5 slow) and Reduce motion (no animation).
Singleton {
    readonly property bool reduceMotion: Settings.reduceMotion
    readonly property real scale: Settings.motionScale

    readonly property int move: reduceMotion ? 0 : 420 * scale  // size/position
    readonly property int fade: reduceMotion ? 0 : 180 * scale  // opacity and color
    readonly property int hover: reduceMotion ? 0 : 150 * scale // hover response
    readonly property real bounce: Settings.designStyle === "geist" ? 0 : 0.4 // 0 = none, 1 = a lot (Geist moves without overshoot)

    readonly property real overshoot: bounce * 2.5
}
