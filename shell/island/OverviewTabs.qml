import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

// In niri's overview every workspace wears a 2 px frame with a folder tab on its
// top-left corner (the tab rises from the frame and melts into its top edge with a
// concave curve; after references/folder-like.jpg).
//
// It is part of the workspaces, not drawn over them: a Bottom-layer surface the size
// of the screen, which niri scales and moves together with each workspace, so it
// follows the overview exactly (gestures too). niri draws that one surface under
// every workspace of the monitor, identical, which is why the tab carries no name:
// it would show the same one on all. Being under the windows, it keeps to the
// space they leave: the tab in the strip the island reserves at the top, the frame
// in the gap niri keeps at the edges.
// Mapped only around the overview: it fades in as niri zooms out and out as it
// zooms back, on niri's own open/close spring (Niri.overviewLook).
PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property var look: Niri.overviewLook
    readonly property real zoom: look.zoom
    property real progress: 0 // 0 closed … 1 open
    property var anim: null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "shell-overview-frame"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    visible: Settings.workspaceOverviewTabs && progress > 0.001

    // a spring's position going 0 → 1 from rest after t seconds (unit mass)
    function springStep(t, s) {
        const w0 = Math.sqrt(s.stiffness);
        const z = s.damping;
        if (Math.abs(z - 1) < 1e-6)
            return 1 - (1 + w0 * t) * Math.exp(-w0 * t);
        if (z > 1) {
            const q = w0 * Math.sqrt(z * z - 1);
            const r1 = -z * w0 + q;
            const r2 = -z * w0 - q;
            return 1 - (r2 * Math.exp(r1 * t) - r1 * Math.exp(r2 * t)) / (r2 - r1);
        }
        const wd = w0 * Math.sqrt(1 - z * z);
        return 1 - Math.exp(-z * w0 * t) * (Math.cos(wd * t) + z * w0 / wd * Math.sin(wd * t));
    }

    Connections {
        target: Niri
        function onOverviewOpenChanged() {
            const to = Niri.overviewOpen ? 1 : 0;
            if (root.look.animate)
                root.anim = { from: root.progress, to: to, t0: Date.now() };
            else
                root.progress = to;
        }
    }

    FrameAnimation {
        running: root.anim !== null
        onTriggered: {
            const a = root.anim;
            const t = (Date.now() - a.t0) / 1000 / root.look.slowdown;
            const k = root.springStep(t, root.look.open);
            const done = t > 0.05 && Math.abs(1 - k) < 0.0005;
            root.progress = done ? a.to : a.from + (a.to - a.from) * k;
            if (done)
                root.anim = null;
        }
    }

    // sizes as they look in the overview; the surface is drawn 1 / zoom bigger
    // because niri scales it down with the workspace
    readonly property real u: 1 / zoom
    readonly property real stroke: 2 * u
    readonly property real inset: stroke / 2                    // the line's centre
    readonly property real th: Appearance.island.compactH - 1   // tab height: the reserved strip
    readonly property real tw: 96 * u                           // tab width
    readonly property real tr: Math.min(8 * u, th / 2)          // tab corners
    readonly property real f: Math.min(6 * u, th / 2)           // the concave curve into the top edge
    readonly property real k: 0.5523                            // cubic approximation of a circular arc

    readonly property real fL: inset
    readonly property real fT: th                               // the frame's top edge, under the tab
    readonly property real fR: width - inset
    readonly property real fB: height - inset
    readonly property real tT: inset                            // the tab's top

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: root.progress

        // the tab's face
        ShapePath {
            fillColor: Appearance.m3.surfaceContainerLowest
            strokeWidth: -1
            startX: root.fL; startY: root.fT
            PathLine { x: root.fL; y: root.tT + root.tr }
            PathCubic {
                x: root.fL + root.tr; y: root.tT
                control1X: root.fL; control1Y: root.tT + root.tr - root.tr * root.k
                control2X: root.fL + root.tr - root.tr * root.k; control2Y: root.tT
            }
            PathLine { x: root.fL + root.tw - root.tr; y: root.tT }
            PathCubic {
                x: root.fL + root.tw; y: root.tT + root.tr
                control1X: root.fL + root.tw - root.tr + root.tr * root.k; control1Y: root.tT
                control2X: root.fL + root.tw; control2Y: root.tT + root.tr - root.tr * root.k
            }
            PathLine { x: root.fL + root.tw; y: root.fT - root.f }
            PathCubic {
                x: root.fL + root.tw + root.f; y: root.fT
                control1X: root.fL + root.tw; control1Y: root.fT - root.f + root.f * root.k
                control2X: root.fL + root.tw + root.f - root.f * root.k; control2Y: root.fT
            }
            PathLine { x: root.fL; y: root.fT }
        }

        // the outline: up the left side into the tab, over it, down the curve,
        // along the top, around (square corners, like the workspace's)
        ShapePath {
            fillColor: "transparent"
            strokeColor: Appearance.m3.outline
            strokeWidth: root.stroke
            joinStyle: ShapePath.MiterJoin
            startX: root.fL; startY: root.fB
            PathLine { x: root.fL; y: root.tT + root.tr }
            PathCubic {
                x: root.fL + root.tr; y: root.tT
                control1X: root.fL; control1Y: root.tT + root.tr - root.tr * root.k
                control2X: root.fL + root.tr - root.tr * root.k; control2Y: root.tT
            }
            PathLine { x: root.fL + root.tw - root.tr; y: root.tT }
            PathCubic {
                x: root.fL + root.tw; y: root.tT + root.tr
                control1X: root.fL + root.tw - root.tr + root.tr * root.k; control1Y: root.tT
                control2X: root.fL + root.tw; control2Y: root.tT + root.tr - root.tr * root.k
            }
            PathLine { x: root.fL + root.tw; y: root.fT - root.f }
            PathCubic {
                x: root.fL + root.tw + root.f; y: root.fT
                control1X: root.fL + root.tw; control1Y: root.fT - root.f + root.f * root.k
                control2X: root.fL + root.tw + root.f - root.f * root.k; control2Y: root.fT
            }
            PathLine { x: root.fR; y: root.fT }
            PathLine { x: root.fR; y: root.fB }
            PathLine { x: root.fL; y: root.fB }
        }
    }
}
