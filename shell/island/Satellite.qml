import QtQuick
import QtQuick.Shapes
import qs.config
import qs.components
import qs.services

// One satellite pill, on either side of the notch. While `wanted`, a piece of the
// notch's end pulls away, stretches a pinched liquid neck, snaps free and shrinks
// into the pill (the content: MediaPill, TimerPill, AgentPill… filling it); when
// not wanted it flows back. Island's slot allocator decides `wanted` and `side`;
// a side change first tucks the pill in, then lets it out on the other side.
// In focus mode (`tucked`) it stays in and a thin crescent parallel to the
// notch's shoulder marks it; hovering the crescent calls it out for a while.
// The media one can also grow into its panel (`open`, a spring), keeping the
// edge nearest the notch.
Item {
    id: root

    required property Item surface        // the island's Surface (its body and radii)
    property string side: "left"          // where the allocator wants it
    property bool wanted: false
    property bool barMode: false
    property bool tucked: false           // focus mode
    property real pillW: 64
    // a pill whose text grows (the agent's finished message) widens smoothly
    Behavior on pillW { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    property real pillH: 24
    property real gap: 12                 // between the resting pill and the notch
    // growing into a panel (media only)
    property bool opened: false
    property real openW: 0
    property real openH: 0
    property real openRadius: Appearance.island.dashRadius

    default property alias content: pill.data
    readonly property alias pill: pill
    readonly property alias crescentZone: zone
    readonly property bool hovered: pillHover.hovered
    readonly property bool zoneVisible: zone.visible
    signal hoverMoved // pill or crescent hover changed (Island tracks the pointer)

    anchors.fill: parent

    // the side it is actually on: only changes while fully tucked in
    property string at: side
    onTChanged: if (t < 0.01 && at !== side) at = side
    onSideChanged: if (t < 0.01) at = side
    readonly property real dir: at === "left" ? -1 : 1

    // out: away from the notch; peek: called out of focus mode by hovering
    property bool peek: false
    readonly property bool out: !barMode && wanted && at === side && (opened || !tucked || peek)
    property real t: out ? 1 : 0
    Behavior on t {
        NumberAnimation {
            // leaving: slow start, fast finish, no overshoot; coming back: the opposite
            duration: 650
            easing.type: root.out ? Easing.InCubic : Easing.OutCubic
        }
    }
    property real open: opened ? 1 : 0
    Behavior on open {
        SpringAnimation { spring: 3.4; damping: 0.3; epsilon: 0.002 }
    }
    readonly property real o: Math.max(0, open)

    function smooth(a, b, x) {
        const u = Math.max(0, Math.min(1, (x - a) / (b - a)));
        return u * u * (3 - 2 * u);
    }
    // phases: it slides out (0 → 1), shrinks into a pill (0.3 → 0.85) while the neck
    // stretches, thins and snaps (0.55 → 0.92)
    readonly property real shrink: smooth(0.3, 0.85, t)
    readonly property real neckK: 1 - smooth(0.55, 0.92, t)
    // for the content
    readonly property real contentOpacity: smooth(0.55, 1, t) * (1 - smooth(0, 0.3, o))
    readonly property real borderOpacity: smooth(0.6, 1, t)
    readonly property real cornerRadius: baseH / 2 + (openRadius - baseH / 2) * Math.min(1, o)


    // the notch's ends
    readonly property real x0: surface.body.x
    readonly property real xr: surface.body.x + surface.body.width
    readonly property real compactH: Appearance.island.compactH

    // the pill: attached = tucked under the notch's end, touching the top edge;
    // free = floating beside the notch, centred on it
    readonly property real baseW: pillW + (40 - pillW) * (1 - shrink)
    readonly property real baseH: pillH + (compactH - pillH) * (1 - shrink)
    readonly property real baseX: at === "left"
        ? (x0 + 6) + ((x0 - gap - pillW) - (x0 + 6)) * t
        : (xr - 6 - baseW) + ((xr + gap) - (xr - 6 - baseW)) * t
    readonly property real baseY: ((compactH - pillH) / 2) * shrink

    // ---- the neck, under both the notch and the pill ----
    Shape {
        id: neck
        anchors.fill: parent
        visible: root.neckK > 0.02 && root.t > 0.02
        preferredRendererType: Shape.CurveRenderer

        readonly property real x1: root.at === "left" ? pill.x + pill.width - pill.height / 2 : pill.x + pill.height / 2
        readonly property real x2: root.at === "left" ? root.x0 + 10 : root.xr - 10
        readonly property real cy: pill.y + pill.height / 2
        readonly property real half: pill.height / 2 * root.neckK
        readonly property real pinch: half * (0.25 + 0.75 * root.neckK) // the middle thins first

        ShapePath {
            fillColor: Appearance.m3.surfaceContainerLowest
            strokeWidth: -1
            startX: neck.x1
            startY: neck.cy - neck.half
            PathQuad { x: neck.x2; y: neck.cy - neck.half; controlX: (neck.x1 + neck.x2) / 2; controlY: neck.cy - neck.pinch }
            PathLine { x: neck.x2; y: neck.cy + neck.half }
            PathQuad { x: neck.x1; y: neck.cy + neck.half; controlX: (neck.x1 + neck.x2) / 2; controlY: neck.cy + neck.pinch }
            PathLine { x: neck.x1; y: neck.cy - neck.half }
        }
    }

    // ---- the pill (and, opened, the panel), holding the content ----
    Item {
        id: pill
        visible: root.t > 0.01
        width: root.baseW + (root.openW - root.baseW) * root.o
        height: root.baseH + (root.openH - root.baseH) * root.o
        // opening keeps the edge nearest the notch
        x: root.at === "left" ? root.baseX + root.baseW - width : root.baseX
        y: root.baseY + (4 - root.baseY) * root.o

        HoverHandler {
            id: pillHover
            onHoveredChanged: root.hoverChanged()
        }
    }

    // ---- focus mode: a ")" (or "(") parallel to the notch's shoulder, `cgap` out ----
    Shape {
        id: arc
        readonly property bool shown: root.tucked && !root.barMode && root.wanted && !root.opened
        readonly property real cgap: 5
        readonly property real y0: root.surface.body.y
        readonly property real ta: root.surface._ta
        readonly property real sideEnd: Math.min(y0 + root.surface.body.height - root.surface._ba, y0 + ta + 8)
        // the shoulder is a circle centred outside the notch
        readonly property real cx: root.at === "left" ? root.x0 - ta : root.xr + ta
        readonly property real sx: root.at === "left" ? root.x0 - cgap : root.xr + cgap

        anchors.fill: parent
        visible: shown && opacity > 0.01
        opacity: 1 - root.t
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: zoneHover.hovered ? Appearance.m3.surfaceFg : Appearance.m3.outline
            strokeWidth: 2.5
            capStyle: ShapePath.RoundCap
            Behavior on strokeColor { ColorAnimation { duration: Motion.hover } }
            PathAngleArc {
                centerX: arc.cx
                centerY: arc.y0 + arc.ta
                radiusX: arc.ta - arc.cgap
                radiusY: arc.ta - arc.cgap
                // from just below the screen edge down to the side
                startAngle: root.at === "left" ? -80 : 260
                sweepAngle: root.at === "left" ? 80 : -80
            }
            PathLine { x: arc.sx; y: Math.max(arc.y0 + arc.ta, arc.sideEnd) }
        }
    }
    // the crescent's hover zone: a strip along the shoulder, not over the notch
    Item {
        id: zone
        x: root.at === "left" ? arc.cx - 4 : root.xr
        y: 0
        width: arc.ta + 4
        height: Math.max(arc.y0 + arc.ta, arc.sideEnd) + 6
        visible: arc.shown
        HoverHandler {
            id: zoneHover
            onHoveredChanged: root.hoverChanged()
        }
    }

    // hovering the crescent (or the pill once it's out) keeps it out; leaving tucks
    // it back after a moment
    function hoverChanged() {
        if (zoneHover.hovered || pillHover.hovered) {
            leave.stop();
            peek = true;
        } else {
            leave.restart();
        }
        hoverMoved();
    }
    Timer {
        id: leave
        interval: 450
        onTriggered: root.peek = false
    }
}
