import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.config

// A glass tube holding `level` (0..1) of liquid: the agents panel's gauge (after
// references/agentes.png), kin to the satellites' liquid necks. The surface is a
// slow wave, a few bubbles rise while `live`, and the liquid turns to the alert
// color when it runs low. Level changes pour in with a soft overshoot. In the Geist
// style a plain bar: no wave, no bubbles, a solid fill.
ClippingRectangle {
    id: root

    property real level: 0
    property bool live: true
    readonly property bool low: level < 0.15

    implicitWidth: 40
    implicitHeight: 96
    radius: Appearance.corner(14)
    color: Appearance.m3.surfaceContainerHigh

    property real shown: level
    Behavior on shown { NumberAnimation { duration: 700; easing.type: Appearance.geist ? Easing.OutCubic : Easing.OutBack; easing.overshoot: 0.8 } }

    readonly property color liquid: low ? Appearance.m3.error : Appearance.m3.primary
    readonly property real surfaceY: height * (1 - Math.max(0, Math.min(1, shown)))

    property real phase: 0
    NumberAnimation on phase {
        running: root.live && root.visible && !Appearance.geist
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: 2600
    }

    // the liquid, its top a gentle wave
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Appearance.geist ? root.liquid : Qt.alpha(root.liquid, 0.82)
            strokeWidth: -1
            PathPolyline {
                path: {
                    const pts = [];
                    const w = root.width, a = root.shown > 0.02 && root.shown < 0.98 && !Appearance.geist ? 2.2 : 0;
                    for (let x = 0; x <= w; x += 2)
                        pts.push(Qt.point(x, root.surfaceY + a * Math.sin(x / w * Math.PI * 2 + root.phase)));
                    pts.push(Qt.point(w, root.height + 1), Qt.point(0, root.height + 1));
                    return pts;
                }
            }
        }
    }
    // a lighter band just under the surface, so it reads as liquid, not a bar
    Rectangle {
        y: root.surfaceY + 3
        width: root.width
        height: 3
        color: Qt.alpha(Appearance.m3.surfaceFg, 0.18)
        visible: root.shown > 0.05 && !Appearance.geist
    }

    // bubbles drifting up through the liquid
    Repeater {
        model: 3
        delegate: Rectangle {
            id: bubble
            required property int index
            readonly property real size: 3 + index
            property real t: 0
            visible: root.live && root.shown > 0.08 && !Appearance.geist
            x: root.width * (0.28 + 0.22 * index) - size / 2
            y: root.height - (root.height - root.surfaceY) * t
            width: size
            height: size
            radius: size / 2
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(Appearance.m3.surfaceContainerLowest, 0.55)
            opacity: 1 - t
            NumberAnimation on t {
                running: bubble.visible && root.visible
                loops: Animation.Infinite
                from: 0
                to: 1
                duration: 2200 + bubble.index * 900
            }
        }
    }
}
