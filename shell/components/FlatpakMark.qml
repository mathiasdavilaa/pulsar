import QtQuick
import QtQuick.Shapes

// The Flatpak logo, drawn from the official artwork (no installed icon font has
// it): a rounded hexagon outline with the cube's right face and a triangle of its
// top face filled. One colour, like a glyph, so it tints the way the other source
// badges do.
// Paths: logo-black.svg from flatpak.org's flatpak-logos.zip
// (github.com/flatpak/flatpak.github.io, static/img/), © the Flatpak project,
// CC BY-SA 4.0. Only the mark (no wordmark), coordinates as in the source group.
Item {
    id: root

    property color color: "white"
    property real size: 14

    implicitWidth: size
    implicitHeight: size

    // the mark's bounds in the source coordinates (the outline's outer edge)
    readonly property real srcX: 196.75585
    readonly property real srcY: 167.808
    readonly property real srcW: 293.8533
    readonly property real srcH: 325.801
    readonly property real k: Math.min(width / srcW, height / srcH)

    Shape {
        // the source's box, scaled to fit and centred
        width: root.srcW
        height: root.srcH
        x: (root.width - root.srcW * root.k) / 2
        y: (root.height - root.srcH * root.k) / 2
        transform: [
            Translate { x: -root.srcX; y: -root.srcY },
            Scale { xScale: root.k; yScale: root.k }
        ]
        preferredRendererType: Shape.CurveRenderer

        // the outline: outer edge minus inner edge (nonzero winding)
        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            strokeWidth: 0
            fillRule: ShapePath.WindingFill
            PathSvg {
                path: "m 218.61226,233.26169 c -13.54108,7.81795 -21.85641,22.22052 -21.85641,37.85641 v 119.18111 c 0,15.63589 8.31533,30.03846 21.85641,37.85641 l 103.21385,59.59055 c 13.54108,7.81794 30.17174,7.81794 43.71282,0 l 103.21386,-59.59055 c 13.54108,-7.81795 21.85641,-22.22052 21.85641,-37.85641 V 271.1181 c 0,-15.63589 -8.31533,-30.03846 -21.85641,-37.85641 L 365.53893,173.67115 c -13.54108,-7.81794 -30.17174,-7.81794 -43.71282,0 z m 130.92667,-31.87772 103.21386,59.59054 c 3.60767,2.08289 5.85641,5.97781 5.85641,10.14359 v 119.18111 c 0,4.16578 -2.24874,8.0607 -5.85641,10.14359 l -103.21386,59.59055 c -3.60767,2.08289 -8.10515,2.08289 -11.71282,0 L 234.61226,400.4428 c -3.60767,-2.08289 -5.85641,-5.97781 -5.85641,-10.14359 V 271.1181 c 0,-4.16578 2.24874,-8.0607 5.85641,-10.14359 l 103.21385,-59.59054 c 3.60767,-2.08289 8.10515,-2.08289 11.71282,0 z"
            }
        }
        // the cube's right face
        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            strokeWidth: 0
            PathSvg { path: "m 474.6092,255.1181 1e-5,151.18111 -130.92667,75.59055 v -151.1811 z" }
        }
        // the triangle of the top face
        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            strokeWidth: 0
            PathSvg { path: "M 343.68252,330.70866 V 179.52756 L 212.75586,255.1181 Z" }
        }
    }
}
