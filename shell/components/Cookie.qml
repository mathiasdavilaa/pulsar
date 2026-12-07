import QtQuick
import QtQuick.Shapes
import qs.config

// Material 3 Expressive "cookie": a circle with a scalloped edge. Filled with
// `color`, or with `fill` (any texture-providing Item, e.g. a hidden Image the
// same size as the cookie: the media pill's album art).
Shape {
    id: root

    property int waves: 8
    property real amplitude: 0.09 // fraction of the radius
    property color color: Appearance.m3.primary
    property Item fill: null

    preferredRendererType: Shape.CurveRenderer
    Behavior on color { ColorAnimation { duration: Motion.fade } }

    readonly property var points: {
        const pts = [];
        const n = 96;
        const R = Math.min(width, height) / 2;
        const r0 = R / (1 + amplitude);
        for (let i = 0; i <= n; i++) {
            const t = i / n * Math.PI * 2;
            const r = r0 * (1 + amplitude * Math.cos(waves * t));
            pts.push(Qt.point(width / 2 + r * Math.cos(t), height / 2 + r * Math.sin(t)));
        }
        return pts;
    }

    ShapePath {
        fillColor: root.fill ? "transparent" : root.color
        fillItem: root.fill
        strokeWidth: -1
        PathPolyline {
            path: root.points
        }
    }
}
