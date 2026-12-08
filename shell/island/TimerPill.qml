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

    // the racing details (Geist): the last five seconds are a race start, five red lights coming on
    // one a second, then all out together as the time runs out
    readonly property bool starting: Appearance.racing && showsTimer && Timers.running && Timers.remaining > 0 && Timers.remaining <= 5000
    readonly property int lit: starting ? Math.min(5, 5 - Math.floor(Timers.remaining / 1000)) : 0

    cursorShape: Qt.PointingHandCursor // it opens the clock panel
    contentWidth: text.implicitWidth + (starting ? lights.implicitWidth + 8 : 0)
    Behavior on contentWidth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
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
    Row {
        id: lights
        anchors.left: text.right
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        visible: opacity > 0.01
        opacity: root.starting ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Repeater {
            model: 5
            delegate: Rectangle {
                required property int index
                readonly property bool isLit: index < root.lit
                width: 6
                height: 6
                radius: 3
                color: isLit ? Appearance.timing.lights : Appearance.m3.surfaceContainerHighest
                Behavior on color { ColorAnimation { duration: 90 } }
            }
        }
    }
}
