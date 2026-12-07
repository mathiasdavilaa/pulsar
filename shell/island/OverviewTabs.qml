import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// In niri's overview, each named workspace (Settings → Workspaces) gets a 2 px frame
// and a folder tab on its top-left corner with the name (the tab rises from the
// frame and melts into its top edge with a concave curve).
//
// niri doesn't say over IPC where workspaces sit in the overview, so this redoes
// its layout (niri 26.04, src/layout/monitor.rs workspaces_render_geo): each is the
// screen scaled by the zoom, centred horizontally, stacked with a gap of a tenth of
// its height, the active one centred; opening, closing and switching follow niri's
// own springs from its config (Niri.overviewLook). A touchpad gesture that drags
// the overview isn't seen: the frames catch up when it settles.
//
// It lives in the overview's backdrop, behind the workspaces, so it looks like part
// of niri: a Background-layer surface that niri's layer rule `place-within-backdrop`
// (shipped in the niri colors template, matugen/templates/niri.kdl) puts there
// (the idea from dux-shell and knoopx/nix). Unlike the Bottom layer, the backdrop
// holds one surface, not a copy per workspace, so each frame can carry its own
// name; the workspaces cover it until they shrink, which is how it appears.
// No space reserved, no input.
PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property var list: Niri.workspacesOn(modelData.name)
    readonly property int activeIndex: Math.max(0, list.findIndex(w => w.is_active))
    readonly property var look: Niri.overviewLook

    // overview progress (0 closed … 1 open) and the workspace in the middle
    property real progress: 0
    property real renderIdx: activeIndex
    readonly property real zoom: 1 - progress * (1 - look.zoom)

    // springs: from `from` toward `to`, started at `t0` (ms); each runs from rest
    property var openAnim: null
    property var switchAnim: null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "shell-overview-tabs"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    // always there while some workspace has a name: only the overview shows the
    // backdrop, and mapping it as the overview opens would miss the first frames
    visible: Settings.workspaceOverviewTabs && Niri.backdropRule && list.some(w => Settings.workspaceName(w) !== "")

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

    function start(from, to, spring) {
        if (!look.animate)
            return null;
        return { from: from, to: to, t0: Date.now(), spring: spring };
    }

    // niri computes each frame for the moment it will be on screen; ours reaches the
    // screen a frame or two after we draw it, so look that far ahead
    property real lead: 10 // ms

    function valueOf(a) {
        const t = (Date.now() + lead - a.t0) / 1000 / look.slowdown;
        const k = springStep(t, a.spring);
        return { v: a.from + (a.to - a.from) * k, done: t > 0.05 && Math.abs(1 - k) < 0.0005 };
    }

    Connections {
        target: Niri
        function onOverviewOpenChanged() {
            const to = Niri.overviewOpen ? 1 : 0;
            if (root.progress === 0)
                root.renderIdx = root.activeIndex; // closed: just be where niri is
            root.openAnim = root.start(root.progress, to, root.look.open);
            if (!root.openAnim)
                root.progress = to;
        }
    }

    onActiveIndexChanged: {
        if (progress === 0) {
            renderIdx = activeIndex;
            return;
        }
        switchAnim = start(renderIdx, activeIndex, look.switch);
        if (!switchAnim)
            renderIdx = activeIndex;
    }

    FrameAnimation {
        running: root.openAnim !== null || root.switchAnim !== null
        onTriggered: {
            if (root.openAnim) {
                const a = root.valueOf(root.openAnim);
                root.progress = a.done ? root.openAnim.to : a.v;
                if (a.done)
                    root.openAnim = null;
            }
            if (root.switchAnim) {
                const a = root.valueOf(root.switchAnim);
                root.renderIdx = a.done ? root.switchAnim.to : a.v;
                if (a.done)
                    root.switchAnim = null;
            }
        }
    }

    Item {
        anchors.fill: parent

        Repeater {
            model: root.list.length

            delegate: Item {
                id: tab
                required property int index
                readonly property var ws: root.list[index] ?? null
                readonly property string name: Settings.workspaceName(ws)
                readonly property bool current: index === root.activeIndex

                // the workspace as niri draws it, then the frame a little outside it
                readonly property real wsW: root.width * root.zoom
                readonly property real wsH: root.height * root.zoom
                readonly property real wsX: (root.width - wsW) / 2
                readonly property real wsY: (root.height - wsH) / 2 + (index - root.renderIdx) * (wsH * 1.1)

                readonly property real d: 6       // frame outside the workspace
                readonly property real r: 12      // frame corners
                readonly property real tr: 10     // tab corners
                readonly property real th: 26     // tab height
                readonly property real f: 10      // the concave curve into the top edge
                readonly property real k: 0.5523  // cubic approximation of a circular arc
                readonly property real fL: wsX - d
                readonly property real fT: wsY - d
                readonly property real fR: wsX + wsW + d
                readonly property real fB: wsY + wsH + d
                readonly property real tw: Math.max(label.implicitWidth + 28, 2 * tr + 8)
                readonly property color line: current ? Appearance.m3.primary : Appearance.m3.outline

                anchors.fill: parent
                visible: name !== "" && fB > 0 && fT - th < root.height

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    // the tab's face
                    ShapePath {
                        fillColor: Appearance.m3.surfaceContainerLowest
                        strokeWidth: -1
                        startX: tab.fL; startY: tab.fT
                        PathLine { x: tab.fL; y: tab.fT - tab.th + tab.tr }
                        PathCubic {
                            x: tab.fL + tab.tr; y: tab.fT - tab.th
                            control1X: tab.fL; control1Y: tab.fT - tab.th + tab.tr - tab.tr * tab.k
                            control2X: tab.fL + tab.tr - tab.tr * tab.k; control2Y: tab.fT - tab.th
                        }
                        PathLine { x: tab.fL + tab.tw - tab.tr; y: tab.fT - tab.th }
                        PathCubic {
                            x: tab.fL + tab.tw; y: tab.fT - tab.th + tab.tr
                            control1X: tab.fL + tab.tw - tab.tr + tab.tr * tab.k; control1Y: tab.fT - tab.th
                            control2X: tab.fL + tab.tw; control2Y: tab.fT - tab.th + tab.tr - tab.tr * tab.k
                        }
                        PathLine { x: tab.fL + tab.tw; y: tab.fT - tab.f }
                        PathCubic {
                            x: tab.fL + tab.tw + tab.f; y: tab.fT
                            control1X: tab.fL + tab.tw; control1Y: tab.fT - tab.f + tab.f * tab.k
                            control2X: tab.fL + tab.tw + tab.f - tab.f * tab.k; control2Y: tab.fT
                        }
                        PathLine { x: tab.fL; y: tab.fT }
                    }

                    // the outline: up the left side into the tab, over it, down the
                    // curve, along the top, around
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: tab.line
                        strokeWidth: 2
                        joinStyle: ShapePath.RoundJoin
                        startX: tab.fL; startY: tab.fB - tab.r
                        PathLine { x: tab.fL; y: tab.fT - tab.th + tab.tr }
                        PathCubic {
                            x: tab.fL + tab.tr; y: tab.fT - tab.th
                            control1X: tab.fL; control1Y: tab.fT - tab.th + tab.tr - tab.tr * tab.k
                            control2X: tab.fL + tab.tr - tab.tr * tab.k; control2Y: tab.fT - tab.th
                        }
                        PathLine { x: tab.fL + tab.tw - tab.tr; y: tab.fT - tab.th }
                        PathCubic {
                            x: tab.fL + tab.tw; y: tab.fT - tab.th + tab.tr
                            control1X: tab.fL + tab.tw - tab.tr + tab.tr * tab.k; control1Y: tab.fT - tab.th
                            control2X: tab.fL + tab.tw; control2Y: tab.fT - tab.th + tab.tr - tab.tr * tab.k
                        }
                        PathLine { x: tab.fL + tab.tw; y: tab.fT - tab.f }
                        PathCubic {
                            x: tab.fL + tab.tw + tab.f; y: tab.fT
                            control1X: tab.fL + tab.tw; control1Y: tab.fT - tab.f + tab.f * tab.k
                            control2X: tab.fL + tab.tw + tab.f - tab.f * tab.k; control2Y: tab.fT
                        }
                        PathLine { x: tab.fR - tab.r; y: tab.fT }
                        PathCubic {
                            x: tab.fR; y: tab.fT + tab.r
                            control1X: tab.fR - tab.r + tab.r * tab.k; control1Y: tab.fT
                            control2X: tab.fR; control2Y: tab.fT + tab.r - tab.r * tab.k
                        }
                        PathLine { x: tab.fR; y: tab.fB - tab.r }
                        PathCubic {
                            x: tab.fR - tab.r; y: tab.fB
                            control1X: tab.fR; control1Y: tab.fB - tab.r + tab.r * tab.k
                            control2X: tab.fR - tab.r + tab.r * tab.k; control2Y: tab.fB
                        }
                        PathLine { x: tab.fL + tab.r; y: tab.fB }
                        PathCubic {
                            x: tab.fL; y: tab.fB - tab.r
                            control1X: tab.fL + tab.r - tab.r * tab.k; control1Y: tab.fB
                            control2X: tab.fL; control2Y: tab.fB - tab.r + tab.r * tab.k
                        }
                    }
                }

                StyledText {
                    id: label
                    x: tab.fL + 14
                    y: tab.fT - tab.th + (tab.th - height) / 2
                    text: tab.name
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: tab.current ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
                }
            }
        }
    }
}
