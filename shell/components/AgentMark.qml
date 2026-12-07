import QtQuick
import QtQuick.Shapes
import qs.config

// An agent's mark: a burst of rounded rays (drawn here, not a copied logo), in the
// agent's colour. `spinning` turns it slowly, like a working indicator.
Shape {
    id: root

    property color color: "#d97757"
    property int rays: 12
    property real thickness: Math.max(1.4, width / 9)
    property bool spinning: false

    preferredRendererType: Shape.CurveRenderer

    RotationAnimation on rotation {
        running: root.spinning && root.visible
        loops: Animation.Infinite
        from: root.rotation
        to: root.rotation + 360
        duration: 6000
    }

    ShapePath {
        fillColor: "transparent"
        strokeColor: root.color
        strokeWidth: root.thickness
        capStyle: ShapePath.RoundCap
        PathMultiline {
            paths: {
                const out = [];
                const c = root.width / 2, R = root.width / 2 - root.thickness / 2;
                for (let i = 0; i < root.rays; i++) {
                    const a = i / root.rays * Math.PI * 2;
                    // alternate long and short rays, a little irregular, like a burst
                    const r0 = R * (i % 2 ? 0.3 : 0.18);
                    const r1 = R * (i % 2 ? 0.78 : 1);
                    out.push([Qt.point(c + r0 * Math.cos(a), c + r0 * Math.sin(a)), Qt.point(c + r1 * Math.cos(a), c + r1 * Math.sin(a))]);
                }
                return out;
            }
        }
    }
}
