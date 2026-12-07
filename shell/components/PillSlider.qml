import QtQuick
import qs.config

// The shell's slider (the control center's volume look): a lit pill fills up to the
// value, a thin handle stands in the gap, and the rest of the track waits beyond it.
// An icon sits inside the fill, a title at the start, a label at the far end (each
// dark over the fill, light over the track). Drag, click or scroll; `moved`
// gives the new value (0–1), the owner sets `value`.
MouseArea {
    id: s

    property real value: 0
    property int code: 0         // an icon inside the fill (0 = none)
    property string title: ""    // at the start, always shown (over the fill or the track)
    property string label: ""    // at the far end, while the fill doesn't reach it
    property bool dim: false     // muted: the fill and handle go quiet
    property bool warn: false    // an alert (a low battery): the fill in the error colour
    property bool wheelMoves: true // false: the wheel passes through (a list around it scrolls)
    signal moved(real v)

    implicitHeight: 40
    cursorShape: Qt.PointingHandCursor
    readonly property real fillW: height + (width - height - 10) * Math.max(0, Math.min(1, value))
    readonly property color accent: warn ? Appearance.m3.error : dim ? Appearance.m3.outline : Appearance.m3.primary

    function at(x) {
        return Math.max(0, Math.min(1, (x - height / 2) / (width - height - 10)));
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

    // the rest of the track, after the handle
    Rectangle {
        x: s.fillW + 10
        width: parent.width - x
        height: parent.height
        radius: Math.min(12, height / 2)
        color: Appearance.m3.surfaceContainerHigh
        visible: width > 2
    }
    // the filled part
    Rectangle {
        width: s.fillW
        height: parent.height
        radius: height / 2
        color: s.accent
        Behavior on width { Anim {} }
        Behavior on color { ColorAnimation { duration: Motion.fade } }
    }
    // the handle: a thin bar in the gap
    Rectangle {
        x: s.fillW + 3
        anchors.verticalCenter: parent.verticalCenter
        width: 4
        height: parent.height + 4
        radius: 2
        color: s.accent
        Behavior on x { Anim {} }
        Behavior on color { ColorAnimation { duration: Motion.fade } }
    }
    Icon {
        visible: s.code !== 0
        x: (s.height - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        code: s.code
        font.pixelSize: Math.round(s.height * 0.4)
        color: s.warn ? Appearance.m3.errorFg : s.dim ? Appearance.m3.surfaceContainerLowest : Appearance.m3.primaryFg
    }
    StyledText {
        id: titleText
        visible: s.title !== ""
        x: s.code !== 0 ? s.height : Math.round(s.height * 0.42)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, s.width - x - 60)
        elide: Text.ElideRight
        text: s.title
        font.weight: Font.Medium
        // dark on the lit fill, light on the track
        color: s.fillW > x + width / 2 ? (s.warn ? Appearance.m3.errorFg : s.dim ? Appearance.m3.surfaceContainerLowest : Appearance.m3.primaryFg) : Appearance.m3.surfaceFg
    }
    StyledText {
        anchors.right: parent.right
        anchors.rightMargin: Math.round(s.height * 0.35)
        anchors.verticalCenter: parent.verticalCenter
        visible: s.label !== ""
        text: s.label
        // like the title: dark once the fill reaches it
        color: s.fillW > x + width / 2 ? (s.warn ? Appearance.m3.errorFg : s.dim ? Appearance.m3.surfaceContainerLowest : Appearance.m3.primaryFg) : Appearance.m3.surfaceVariantFg
        font.pixelSize: Appearance.font.small
        font.features: { "tnum": 1 }
    }
}
