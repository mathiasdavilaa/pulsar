import QtQuick
import QtQuick.Shapes
import qs.config

// The trace a tucked-away pill leaves in focus mode: a thin "(" arc, the left
// cap of the pill peeking out from where it hid. Hover it and the pill comes back.
Shape {
    id: root

    property color color: Appearance.m3.outline
    property real thickness: 2.5
    property real sweep: 110 // degrees of the cap that show

    implicitWidth: 10
    implicitHeight: 20
    preferredRendererType: Shape.CurveRenderer

    // the arc belongs to a circle whose left edge touches our left edge
    readonly property real r: height / 2 - thickness / 2

    ShapePath {
        fillColor: "transparent"
        strokeColor: root.color
        strokeWidth: root.thickness
        capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: root.thickness / 2 + root.r
            centerY: root.height / 2
            radiusX: root.r
            radiusY: root.r
            startAngle: 180 - root.sweep / 2
            sweepAngle: root.sweep
        }
    }
}
