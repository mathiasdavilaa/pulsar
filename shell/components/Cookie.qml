import QtQuick
import QtQuick.Shapes
import qs.config
import "nixflake.js" as Nix

// Material 3 Expressive "cookie": a circle with a scalloped edge. Filled with
// `color`, or with `fill` (any texture-providing Item, e.g. a hidden Image: the
// media pill's album art). The fill is centred and scaled to cover the cookie: the
// shape alone would draw the texture at its natural size from its top-left corner
// (a 192×96 cover in an 18 px pill showed only a zoomed-in corner).
// With Settings.nixosCookies (an easter egg) every cookie is the NixOS snowflake.
Shape {
    id: root

    property int waves: 8
    property real amplitude: 0.09 // fraction of the radius
    // the Geist style has no cookies: a plain circle
    readonly property real amp: Appearance.geist ? 0 : amplitude
    property color color: Appearance.m3.primary
    property Item fill: null

    // the fill's natural size (an Image's loaded size), and how to cover the cookie with it
    readonly property real fillW: fill ? (fill.implicitWidth || fill.width) : 0
    readonly property real fillH: fill ? (fill.implicitHeight || fill.height) : 0
    readonly property real fillScale: fillW > 0 && fillH > 0 ? Math.max(width / fillW, height / fillH) : 1

    preferredRendererType: Shape.CurveRenderer
    Behavior on color { ColorAnimation { duration: Motion.fade } }

    readonly property bool nix: Settings.nixosCookies
    // an album cover in the Geist style: a square with small corners, not a circle
    property bool squareInGeist: false
    readonly property bool square: squareInGeist && Appearance.geist && !nix
    // a square stands upright (a cover that turned like a record stops level)
    Binding {
        target: root
        property: "rotation"
        value: 0
        when: root.square
    }
    readonly property var outlines: nix
        ? Nix.polygons(width / 2, height / 2, Math.min(width, height) / 2).map(p => p.map(([x, y]) => Qt.point(x, y)))
        : square ? [squarePoints] : [points]
    readonly property var squarePoints: {
        const pts = [];
        const w = width, h = height, r = Math.min(Math.min(w, h) * 0.08, 12);
        const corners = [[w - r, r, -Math.PI / 2], [w - r, h - r, 0], [r, h - r, Math.PI / 2], [r, r, Math.PI]];
        for (const [cx, cy, a0] of corners)
            for (let i = 0; i <= 8; i++) {
                const a = a0 + i / 8 * Math.PI / 2;
                pts.push(Qt.point(cx + r * Math.cos(a), cy + r * Math.sin(a)));
            }
        pts.push(pts[0]);
        return pts;
    }

    readonly property var points: {
        const pts = [];
        const n = 96;
        const R = Math.min(width, height) / 2;
        const r0 = R / (1 + amp);
        for (let i = 0; i <= n; i++) {
            const t = i / n * Math.PI * 2;
            const r = r0 * (1 + amp * Math.cos(waves * t));
            pts.push(Qt.point(width / 2 + r * Math.cos(t), height / 2 + r * Math.sin(t)));
        }
        return pts;
    }

    ShapePath {
        fillColor: root.fill ? "transparent" : root.color
        fillItem: root.fill
        fillTransform: PlanarTransform.fromAffineMatrix(root.fillScale, 0, 0, root.fillScale,
            (root.width - root.fillW * root.fillScale) / 2, (root.height - root.fillH * root.fillScale) / 2)
        strokeWidth: -1
        PathMultiline {
            paths: root.outlines
        }
    }
}
