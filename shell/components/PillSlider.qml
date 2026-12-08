import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.config

// The shell's slider (also the panels' gauges, with `enabled: false`). Drag, click or
// scroll; `moved` gives the new value (0–1), the owner sets `value`. Four looks, from
// Settings.sliderStyle (the user is trying new ones):
//  - pill:  the control center's original: a lit pill fills up to the value, a thin
//           handle in the gap, the rest of the track beyond; the icon inside the fill,
//           the title at the start and the label at the end (dark over the fill)
//  - block: one solid block, the fill growing inside it and cut straight (iOS's
//           control center); the same icon, title and label on top
//  - wave:  the title and label on a line above; below, the filled part a gentle
//           moving wave up to a small cookie knob, a thin line after it (Material 3
//           Expressive's wavy progress, with the shell's cookie)
//  - dots:  the title and label above; below, a row of dots lit up to the value, the
//           last lit one a cookie (like the workspace dots)
MouseArea {
    id: s

    property real value: 0
    property int code: 0         // an icon (0 = none)
    property string title: ""    // at the start
    property string label: ""    // at the far end
    property bool dim: false     // muted: the fill and handle go quiet
    property bool warn: false    // an alert (a low battery): the fill in the error colour
    property bool wheelMoves: true // false: the wheel passes through (a list around it scrolls)
    signal moved(real v)

    property string look: Settings.sliderStyle // (settable: tests show them side by side)
    readonly property real v: Math.max(0, Math.min(1, value))

    implicitHeight: 40
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    readonly property color accent: warn ? Appearance.m3.error : dim ? Appearance.m3.outline : Appearance.m3.primary
    readonly property color onAccent: warn ? Appearance.m3.errorFg : dim ? Appearance.m3.surfaceContainerLowest : Appearance.m3.primaryFg

    // ---- where a value sits, per look ----
    // pill: the fill's width
    readonly property real fillW: height + (width - height - 10) * v
    // wave / dots: the track under the text line
    readonly property real trackX: code !== 0 ? height : 10
    readonly property real trackW: width - trackX - 10
    readonly property real trackY: height * 0.7

    function at(x) {
        if (look === "pill")
            return Math.max(0, Math.min(1, (x - height / 2) / (width - height - 10)));
        if (look === "block")
            return Math.max(0, Math.min(1, x / width));
        return Math.max(0, Math.min(1, (x - trackX) / trackW));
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

    // the value as drawn, gliding (each look reads this)
    property real shown: v
    Behavior on shown { Anim {} }

    // ================= pill =================
    Item {
        anchors.fill: parent
        visible: s.look === "pill"
        readonly property real fw: s.height + (s.width - s.height - 10) * s.shown
        // the rest of the track, after the handle
        Rectangle {
            x: parent.fw + 10
            width: parent.width - x
            height: parent.height
            radius: Math.min(12, height / 2)
            color: Appearance.m3.surfaceContainerHigh
            visible: width > 2
        }
        // the filled part
        Rectangle {
            width: parent.fw
            height: parent.height
            radius: height / 2
            color: s.accent
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
        // the handle: a thin bar in the gap
        Rectangle {
            x: parent.fw + 3
            anchors.verticalCenter: parent.verticalCenter
            width: 4
            height: parent.height + 4
            radius: 2
            color: s.accent
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
    }

    // ================= block =================
    ClippingRectangle {
        anchors.fill: parent
        visible: s.look === "block"
        radius: Math.min(16, height / 2.6)
        color: Appearance.m3.surfaceContainerHigh
        Rectangle {
            width: parent.width * s.shown
            height: parent.height
            color: s.accent
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
    }

    // the icon, title and label inside (pill and block)
    Item {
        anchors.fill: parent
        visible: s.look === "pill" || s.look === "block"
        readonly property real edge: s.look === "pill" ? s.height + (s.width - s.height - 10) * s.shown : s.width * s.shown
        Icon {
            visible: s.code !== 0
            x: (s.height - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            code: s.code
            font.pixelSize: Math.round(s.height * 0.4)
            color: parent.edge > x + width / 2 ? s.onAccent : Appearance.m3.surfaceFg
        }
        StyledText {
            visible: s.title !== ""
            x: s.code !== 0 ? s.height : Math.round(s.height * 0.42)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, s.width - x - 60)
            elide: Text.ElideRight
            text: s.title
            font.weight: Font.Medium
            // dark on the lit fill, light on the track
            color: parent.edge > x + width / 2 ? s.onAccent : Appearance.m3.surfaceFg
        }
        StyledText {
            anchors.right: parent.right
            anchors.rightMargin: Math.round(s.height * 0.35)
            anchors.verticalCenter: parent.verticalCenter
            visible: s.label !== ""
            text: s.label
            color: parent.edge > x + width / 2 ? s.onAccent : Appearance.m3.surfaceVariantFg
            font.pixelSize: Appearance.font.small
            font.features: { "tnum": 1 }
        }
    }

    // ================= wave and dots: a text line above the track =================
    Item {
        anchors.fill: parent
        visible: s.look === "wave" || s.look === "dots"

        // the icon in a tonal circle at the start
        Rectangle {
            visible: s.code !== 0
            x: 4
            anchors.verticalCenter: parent.verticalCenter
            width: s.height - 8
            height: width
            radius: width / 2
            color: Appearance.m3.surfaceContainerHigh
            Icon {
                anchors.centerIn: parent
                code: s.code
                font.pixelSize: Math.round(s.height * 0.36)
                color: s.warn ? Appearance.m3.error : s.dim ? Appearance.m3.outline : Appearance.m3.surfaceFg
            }
        }
        StyledText {
            id: lineTitle
            x: s.trackX
            y: s.trackY - s.height * 0.34 - height
            visible: s.title !== ""
            width: Math.min(implicitWidth, s.trackW - lineLabel.implicitWidth - 12)
            elide: Text.ElideRight
            text: s.title
            font.pixelSize: Appearance.font.small
            font.weight: Font.Medium
        }
        StyledText {
            id: lineLabel
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.baseline: s.title !== "" ? lineTitle.baseline : undefined
            y: s.trackY - s.height * 0.34 - height
            visible: s.label !== ""
            text: s.label
            font.pixelSize: Appearance.font.small
            font.features: { "tnum": 1 }
            color: s.warn ? Appearance.m3.error : Appearance.m3.surfaceVariantFg
        }
    }

    // ---- wave: the filled part ripples up to a cookie knob ----
    Item {
        anchors.fill: parent
        visible: s.look === "wave"
        readonly property real knobX: s.trackX + s.trackW * s.shown
        readonly property real knob: Math.round(s.height * 0.36)

        // the rest: a thin line after the knob
        Rectangle {
            x: parent.knobX + parent.knob / 2 + 3
            width: Math.max(0, s.trackX + s.trackW - x)
            y: s.trackY - 1
            height: 2
            radius: 1
            color: Appearance.m3.surfaceContainerHighest
        }
        // the wave, moving slowly along (still when muted, or for a gauge)
        Shape {
            id: wave
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            property real phase: 0
            NumberAnimation on phase {
                running: s.look === "wave" && s.visible && !s.dim
                loops: Animation.Infinite
                from: 0
                to: Math.PI * 2
                duration: 1800
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: s.accent
                strokeWidth: 3
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathPolyline {
                    path: {
                        const pts = [];
                        const x0 = s.trackX + 1.5, x1 = Math.max(x0, s.trackX + s.trackW * s.shown - 9);
                        const amp = s.dim ? 0 : Math.min(2.6, s.height * 0.065), len = 16;
                        for (let x = x0; x <= x1; x += 1.5)
                            pts.push(Qt.point(x, s.trackY + amp * Math.sin((x - x0) / len * Math.PI * 2 - wave.phase)));
                        if (pts.length < 2)
                            pts.push(Qt.point(x0, s.trackY), Qt.point(x0 + 0.1, s.trackY));
                        return pts;
                    }
                }
            }
        }
        Cookie {
            x: parent.knobX - width / 2
            y: s.trackY - height / 2
            width: parent.knob
            height: parent.knob
            amplitude: 0.11
            color: s.accent
            rotation: s.shown * 360
        }
    }

    // ---- dots: lit up to the value, the last lit one a cookie ----
    Item {
        anchors.fill: parent
        visible: s.look === "dots"
        readonly property int n: Math.max(5, Math.floor(s.trackW / 12) + 1)
        readonly property real gapX: s.trackW / (n - 1)
        // how many are lit (the first always shows the start)
        readonly property int lit: Math.round(s.shown * (n - 1))
        Repeater {
            model: parent.n
            delegate: Item {
                id: dot
                required property int index
                readonly property bool isOn: index <= dots.lit
                readonly property bool head: index === dots.lit
                x: s.trackX + index * dots.gapX - width / 2
                y: s.trackY - height / 2
                width: 14
                height: 14
                Rectangle {
                    anchors.centerIn: parent
                    visible: !dot.head
                    width: dot.isOn ? 6 : 4
                    height: width
                    radius: width / 2
                    color: dot.isOn ? s.accent : Appearance.m3.surfaceContainerHighest
                    Behavior on width { NumberAnimation { duration: Motion.fade } }
                }
                Cookie {
                    anchors.fill: parent
                    visible: dot.head
                    amplitude: 0.11
                    color: s.accent
                }
            }
        }
        id: dots
    }
}
