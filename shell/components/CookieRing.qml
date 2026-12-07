import QtQuick
import QtQuick.Shapes
import qs.config

// Progress drawn along a cookie's scalloped outline, clockwise from 12 o'clock:
// a dim track all around and the lit part up to `value` (0..1). The timer pill's
// badge.
Shape {
    id: root

    property real value: 0
    property int waves: 8
    property real amplitude: 0.1
    property real thickness: 2.5
    property color color: Appearance.m3.primary
    property color trackColor: Appearance.m3.surfaceContainerHighest

    preferredRendererType: Shape.CurveRenderer

    // the outline, as points from the top going clockwise (n + 1, closed)
    readonly property int n: 96
    readonly property var points: {
        const pts = [];
        const R = Math.min(width, height) / 2 - thickness / 2;
        const r0 = R / (1 + amplitude);
        for (let i = 0; i <= n; i++) {
            const t = -Math.PI / 2 + i / n * Math.PI * 2;
            const r = r0 * (1 + amplitude * Math.cos(waves * (t + Math.PI / 2)));
            pts.push(Qt.point(width / 2 + r * Math.cos(t), height / 2 + r * Math.sin(t)));
        }
        return pts;
    }
    readonly property var lit: points.slice(0, Math.max(2, Math.round(Math.max(0, Math.min(1, value)) * n) + 1))

    ShapePath {
        fillColor: "transparent"
        strokeColor: root.trackColor
        strokeWidth: root.thickness
        joinStyle: ShapePath.RoundJoin
        PathPolyline { path: root.points }
    }
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.value > 0.001 ? root.color : "transparent"
        strokeWidth: root.thickness
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathPolyline { path: root.lit }
    }
}
