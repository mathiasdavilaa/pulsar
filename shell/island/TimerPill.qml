import QtQuick
import qs.config
import qs.components
import qs.services

// The timer satellite (a SatellitePill): a ring along the badge cookie's outline
// shows the countdown's progress (or, with only the stopwatch running, the current
// minute); beside it the time in Geist Mono. Paused, it all dims. A click opens the clock panel.
SatellitePill {
    id: root

    // the timer wins when both are going
    readonly property bool showsTimer: Timers.running || (Timers.left > 0 && Timers.left < Timers.duration)
    // a pomodoro break says so before its time
    readonly property string label: showsTimer ? (Timers.pomodoro && Timers.phase !== "focus" ? "Break " : "") + Timers.format(Timers.remaining, false) : Timers.format(Timers.elapsed, false)
    readonly property real progress: showsTimer ? Timers.progress : (Timers.elapsed % 60000) / 60000
    readonly property bool paused: showsTimer ? !Timers.running : !Timers.swRunning
    readonly property bool hovered: containsMouse

    cursorShape: Qt.PointingHandCursor // it opens the clock panel
    contentWidth: text.implicitWidth
    badgeColor: "transparent"
    badge: CookieRing {
        anchors.fill: parent
        value: root.progress
        thickness: 2.2
        color: root.paused ? Appearance.m3.outline : Appearance.m3.primary
        Behavior on color { ColorAnimation { duration: Motion.fade } }
    }

    StyledText {
        id: text
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        font.family: Appearance.font.mono
        font.pixelSize: 11
        font.weight: Font.Medium
        font.features: { "tnum": 1 }
        color: root.paused ? Appearance.m3.surfaceVariantFg : Appearance.m3.surfaceFg
    }
}
