.pragma library

// Small color toolkit for the Material-style palette: sRGB <-> CIELAB/LCh.
// Material 3 "tone" is CIELAB L*, so a tonal palette is just LCh at fixed hue
// and chroma with varying L. Out-of-gamut colors lose chroma until they fit.

function srgbToLinear(c) {
    return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

function linearToSrgb(c) {
    return c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;
}

const Xn = 0.95047, Yn = 1.0, Zn = 1.08883;

function f(t) {
    return t > 216 / 24389 ? Math.cbrt(t) : (24389 / 27 * t + 16) / 116;
}

function finv(t) {
    const t3 = t * t * t;
    return t3 > 216 / 24389 ? t3 : (116 * t - 16) / (24389 / 27);
}

// r, g, b in 0..1 -> [L, a, b]
function rgbToLab(r, g, b) {
    const R = srgbToLinear(r), G = srgbToLinear(g), B = srgbToLinear(b);
    const X = 0.4124564 * R + 0.3575761 * G + 0.1804375 * B;
    const Y = 0.2126729 * R + 0.7151522 * G + 0.0721750 * B;
    const Z = 0.0193339 * R + 0.1191920 * G + 0.9503041 * B;
    const fx = f(X / Xn), fy = f(Y / Yn), fz = f(Z / Zn);
    return [116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)];
}

// [L, a, b] -> [r, g, b] (may be out of 0..1)
function labToRgb(L, a, b) {
    const fy = (L + 16) / 116, fx = fy + a / 500, fz = fy - b / 200;
    const X = Xn * finv(fx), Y = Yn * finv(fy), Z = Zn * finv(fz);
    const R = 3.2404542 * X - 1.5371385 * Y - 0.4985314 * Z;
    const G = -0.9692660 * X + 1.8760108 * Y + 0.0415560 * Z;
    const B = 0.0556434 * X - 0.2040259 * Y + 1.0572252 * Z;
    return [linearToSrgb(R), linearToSrgb(G), linearToSrgb(B)];
}

function inGamut(rgb) {
    return rgb.every(c => c >= -0.0005 && c <= 1.0005);
}

// [L, C, h] of a QML color
function lch(color) {
    const lab = rgbToLab(color.r, color.g, color.b);
    const C = Math.hypot(lab[1], lab[2]);
    let h = Math.atan2(lab[2], lab[1]) * 180 / Math.PI;
    if (h < 0)
        h += 360;
    return [lab[0], C, h];
}

// Tone (L*), chroma and hue -> "#rrggbb", reducing chroma to stay in sRGB.
function tone(T, C, h) {
    const rad = h * Math.PI / 180;
    let lo = 0, hi = C, rgb = labToRgb(T, C * Math.cos(rad), C * Math.sin(rad));
    if (!inGamut(rgb)) {
        for (let i = 0; i < 18; i++) {
            const mid = (lo + hi) / 2;
            const t = labToRgb(T, mid * Math.cos(rad), mid * Math.sin(rad));
            if (inGamut(t)) {
                lo = mid;
                rgb = t;
            } else {
                hi = mid;
            }
        }
        rgb = labToRgb(T, lo * Math.cos(rad), lo * Math.sin(rad));
    }
    const hex = rgb.map(c => Math.round(Math.max(0, Math.min(1, c)) * 255).toString(16).padStart(2, "0"));
    return "#" + hex.join("");
}

// Pick the seed among quantized colors: the most colorful one that is neither
// near-black nor near-white.
function pickSeed(colors) {
    let best = null, bestScore = -1;
    for (const c of colors) {
        const v = lch(c);
        const usable = v[0] > 15 && v[0] < 92;
        const score = v[1] * (usable ? 1 : 0.3);
        if (score > bestScore) {
            bestScore = score;
            best = v;
        }
    }
    return best ?? [50, 0, 260];
}

// Material 3 dark scheme from a seed [L, C, h].
function darkScheme(seed) {
    const h = seed[2];
    const sc = seed[1];
    const pc = Math.max(26, Math.min(56, sc));      // primary chroma
    const nc = Math.min(5, sc / 6);                  // neutral (surfaces)
    const nvc = Math.min(9, sc / 4);                 // neutral variant
    const p = T => tone(T, pc, h);
    const s = T => tone(T, Math.min(18, pc / 3), h);
    const t = T => tone(T, Math.max(22, pc * 0.6), (h + 60) % 360);
    const n = T => tone(T, nc, h);
    const nv = T => tone(T, nvc, h);
    const e = T => tone(T, 70, 28);
    return {
        primary: p(80), onPrimary: p(20), primaryContainer: p(30), onPrimaryContainer: p(90),
        secondary: s(80), onSecondary: s(20), secondaryContainer: s(30), onSecondaryContainer: s(90),
        tertiary: t(80), onTertiary: t(20), tertiaryContainer: t(30), onTertiaryContainer: t(90),
        error: e(80), onError: e(20), errorContainer: e(30), onErrorContainer: e(90),
        surface: n(6), surfaceDim: n(6), surfaceBright: n(24),
        surfaceContainerLowest: n(4), surfaceContainerLow: n(10), surfaceContainer: n(12),
        surfaceContainerHigh: n(17), surfaceContainerHighest: n(22),
        onSurface: n(90), onSurfaceVariant: nv(80), outline: nv(60), outlineVariant: nv(30),
        inverseSurface: n(90), inverseOnSurface: n(20), inversePrimary: p(40)
    };
}
