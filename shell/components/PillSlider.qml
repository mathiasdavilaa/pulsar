import QtQuick
import Quickshell.Widgets
import qs.config

// The shell's slider (also the panels' gauges, with `enabled: false`): one solid
// block, the fill growing inside it and cut straight (iOS's control center; picked
// by the user over the earlier split pill, a wave and dots). The icon, the title at
// the start and the label at the end sit on top, each dark over the fill and light
// over the track. Drag, click or scroll; `moved` gives the new value (0–1), the
// owner sets `value`.
MouseArea {
    id: s

    property real value: 0
    property int code: 0         // an icon at the start (0 = none)
    property string title: ""    // at the start
    property string label: ""    // at the far end
    property bool dim: false     // muted: the fill goes quiet
    property bool warn: false    // an alert (a low battery): the fill in the error colour
    property bool wheelMoves: true // false: the wheel passes through (a list around it scrolls)
    signal moved(real v)

    implicitHeight: 40
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    readonly property color accent: warn ? Appearance.m3.error : dim ? Appearance.m3.outline : Appearance.m3.primary
    readonly property color onAccent: warn ? Appearance.m3.errorFg : dim ? Appearance.m3.surfaceContainerLowest : Appearance.m3.primaryFg

    function at(x) {
        return Math.max(0, Math.min(1, x / width));
    }
    onPressed: mouse => moved(at(mouse.x))
    onPositionChanged: mouse => { if (pressed) moved(at(mouse.x)); }
    onWheel: wheel => {
        if (!wheelMoves) {
            wheel.accepted = false;
            return;
        }
        moved(Math.max(0, Math.min(1, value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))));
    }

    // the value as drawn, gliding
    property real shown: Math.max(0, Math.min(1, value))
    Behavior on shown { Anim {} }
    // where the fill ends
    readonly property real edge: width * shown

    ClippingRectangle {
        anchors.fill: parent
        radius: Math.min(16, height / 2.6)
        color: Appearance.m3.surfaceContainerHigh
        Rectangle {
            width: s.edge
            height: parent.height
            color: s.accent
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
    }

    Icon {
        visible: s.code !== 0
        x: (s.height - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        code: s.code
        font.pixelSize: Math.round(s.height * 0.4)
        color: s.edge > x + width / 2 ? s.onAccent : Appearance.m3.surfaceFg
    }
    StyledText {
        visible: s.title !== ""
        x: s.code !== 0 ? s.height : Math.round(s.height * 0.42)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, s.width - x - 60)
        elide: Text.ElideRight
        text: s.title
        font.weight: Font.Medium
        color: s.edge > x + width / 2 ? s.onAccent : Appearance.m3.surfaceFg
    }
    StyledText {
        anchors.right: parent.right
        anchors.rightMargin: Math.round(s.height * 0.35)
        anchors.verticalCenter: parent.verticalCenter
        visible: s.label !== ""
        text: s.label
        color: s.edge > x + width / 2 ? s.onAccent : Appearance.m3.surfaceVariantFg
        font.pixelSize: Appearance.font.small
        font.features: { "tnum": 1 }
    }
}
