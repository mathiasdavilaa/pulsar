import QtQuick
import QtQuick.Shapes
import qs.config

// The shell's morphing shape. One path describes bar, notch and island;
// switching modes just animates these numbers.
//
// Signed corners:
//   topCorner    > 0  convex top corner (island)
//                < 0  concave "shoulder" running along the top edge (notch)
//   bottomCorner > 0  convex bottom corner (notch / island)
//                < 0  concave flare running down the sides (attached bar)
Item {
    id: root

    property real bodyWidth: width
    property real bodyHeight: Appearance.bar.height
    property real bodyY: 0
    property real topCorner: 0
    property real bottomCorner: 0
    property color color: Appearance.color.surface
    property color borderColor: Appearance.color.border
    property real borderWidth: Appearance.bar.border

    // Body rectangle: anchors the content and serves as the input mask.
    readonly property alias body: bodyItem

    Behavior on bodyWidth { Anim {} }
    Behavior on bodyY { Anim {} }
    Behavior on bodyHeight { Anim {} }
    Behavior on topCorner { Anim {} }
    Behavior on bottomCorner { Anim {} }
    Behavior on color { ColorAnimation { duration: Motion.fade } }
    Behavior on borderColor { ColorAnimation { duration: Motion.fade } }

    // ---- clamped geometry (animation overshoot never leaves the window) ----
    readonly property real _w: Math.max(0, Math.min(bodyWidth, width))
    readonly property real _x0: (width - _w) / 2
    readonly property real _x1: _x0 + _w
    readonly property real _y0: Math.max(0, bodyY)
    readonly property real _h: Math.max(0, bodyHeight)
    readonly property real _y1: _y0 + _h
    readonly property real _t: topCorner < 0
        ? -Math.min(-topCorner, _x0, _h / 2)
        : Math.min(topCorner, _w / 2, _h / 2)
    readonly property real _b: bottomCorner < 0
        ? -Math.min(-bottomCorner, _w / 2, Math.max(0, height - _y1))
        : Math.min(bottomCorner, _w / 2, _h / 2)
    readonly property real _ta: Math.abs(_t)
    readonly property real _ba: Math.abs(_b)
    readonly property real _k: 0.5523 // cubic approximation of a circular arc

    // Edges touching the window border are pushed outside it, so the
    // stroke never shows at the seam with the screen or the bar.
    readonly property real _px0: _x0 <= 0.5 ? -2 : _x0
    readonly property real _px1: _x1 >= width - 0.5 ? width + 2 : _x1
    readonly property real _py0: _y0 <= 0.5 ? -2 : _y0

    Item {
        id: bodyItem
        x: root._x0
        y: root._y0
        width: root._w
        height: root._h
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.color
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            strokeWidth: root.borderWidth > 0 ? root.borderWidth : -1
            joinStyle: ShapePath.RoundJoin

            // top-left corner → top edge
            startX: root._px0 + root._t
            startY: root._py0
            PathLine { x: root._px1 - root._t; y: root._py0 }
            // top-right corner
            PathCubic {
                x: root._px1; y: root._y0 + root._ta
                control1X: root._px1 - root._t + root._t * root._k; control1Y: root._py0
                control2X: root._px1; control2Y: root._y0 + root._ta - root._ta * root._k
            }
            PathLine { x: root._px1; y: root._y1 - root._b }
            // bottom-right corner
            PathCubic {
                x: root._px1 - root._ba; y: root._y1
                control1X: root._px1; control1Y: root._y1 - root._b + root._b * root._k
                control2X: root._px1 - root._ba + root._ba * root._k; control2Y: root._y1
            }
            PathLine { x: root._px0 + root._ba; y: root._y1 }
            // bottom-left corner
            PathCubic {
                x: root._px0; y: root._y1 - root._b
                control1X: root._px0 + root._ba - root._ba * root._k; control1Y: root._y1
                control2X: root._px0; control2Y: root._y1 - root._b + root._b * root._k
            }
            PathLine { x: root._px0; y: root._y0 + root._ta }
            // close at the top-left corner
            PathCubic {
                x: root._px0 + root._t; y: root._py0
                control1X: root._px0; control1Y: root._y0 + root._ta - root._ta * root._k
                control2X: root._px0 + root._t - root._t * root._k; control2Y: root._py0
            }
        }
    }
}
