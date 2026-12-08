.pragma library

// The NixOS snowflake (Settings.nixosCookies, an easter egg: every cookie becomes
// it): six lambdas turned 60° apart around a hexagonal hole, drawn from scratch
// (the λ is two parallelogram strokes on a triangular grid) rather than copied from
// the official artwork. Coordinates are [x, y] pairs, y down, centred on (cx, cy)
// and scaled so the farthest point lies on radius R.

const h = Math.sqrt(3) / 2;
// one λ, y up: the long stroke from top-left to bottom-right, the short one
// from its middle down to the bottom-left
const lambda = [[0, 4 * h], [1, 4 * h], [3, 0], [2, 0], [1.5, h], [1, 0], [0, 0], [1, 2 * h]];
const offset = [-1.55, -4.35]; // where each λ sits from the centre: interlocked, a thin slit between them

const unit = (() => {
    const polys = [];
    for (let k = 0; k < 6; k++) {
        const a = -k * Math.PI / 3, c = Math.cos(a), s = Math.sin(a); // clockwise on screen
        polys.push(lambda.map(([x, y]) => {
            x += offset[0];
            y += offset[1];
            return [x * c - y * s, -(x * s + y * c)];
        }));
    }
    const far = Math.max(...[].concat(...polys).map(([x, y]) => Math.hypot(x, y)));
    return polys.map(p => p.map(([x, y]) => [x / far, y / far]));
})();

// six closed outlines
function polygons(cx, cy, R) {
    return unit.map(p => p.concat([p[0]]).map(([x, y]) => [cx + x * R, cy + y * R]));
}

// the same outlines with each edge split into small steps, so a part of them can be
// lit (CookieRing's progress, lambda after lambda)
function dense(cx, cy, R, step) {
    return polygons(cx, cy, R).map(p => {
        const out = [p[0]];
        for (let i = 1; i < p.length; i++) {
            const [x0, y0] = p[i - 1], [x1, y1] = p[i];
            const n = Math.max(1, Math.ceil(Math.hypot(x1 - x0, y1 - y0) / step));
            for (let j = 1; j <= n; j++)
                out.push([x0 + (x1 - x0) * j / n, y0 + (y1 - y0) * j / n]);
        }
        return out;
    });
}
