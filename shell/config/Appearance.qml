pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "color.js" as Color

// Visual tokens. The UI is written against Material 3 roles (`m3.*`), and the
// scheme behind them is switchable:
//  - "tracing":   the Tracing theme (OLED black, monochrome chrome, hues only for
//                 meaning) mapped onto the M3 roles. This is the active theme.
//  - "matugen":   a Material 3 dark scheme generated from the wallpaper by matugen (Zenith).
Singleton {
    id: root

    // Set from shell.qml (bound to Wallpapers.current) to avoid a config->services import cycle.
    property string wallpaper: ""

    // "tracing" | "matugen"
    property string theme: "tracing"
    // saved in the settings: restored once they load, written back on every change
    // the first day of the week: the locale's, unless the settings pick one
    readonly property int firstDay: Settings.weekStart < 0 ? locale.firstDayOfWeek : Settings.weekStart
    readonly property bool settingsReady: Settings.ready
    onSettingsReadyChanged: if (settingsReady) theme = Settings.theme === "wallpaper" ? "matugen" : Settings.theme // its old name
    onThemeChanged: if (settingsReady) Settings.theme = theme

    // ---- wallpaper -> seed -> scheme (only analyzed in the "matugen" theme, without matugen) ----
    property var seed: [55, 36, 250] // L, C, h fallback until the wallpaper is analyzed
    readonly property var scheme: geist ? geistScheme : theme === "tracing" ? tracingScheme : (wallpaperPalette ?? Color.darkScheme(seed))

    // ---- the design style (Settings.designStyle; a trial of the identity lab) ----
    // "pulsar": the shell's own shapes (pills, cookies, round cards).
    // "geist":  Vercel's Geist Design System (vercel.com/geist): its dark grays, #ededed
    //           text and primary, blue only for what's on, small corners (6–8 px on
    //           controls, 12 at most on cards), circles instead of cookies, tighter
    //           headings. Every corner in the shell goes through round()/corner(), so
    //           "pulsar" gives exactly the numbers it always had.
    readonly property string style: Settings.designStyle
    readonly property bool geist: style === "geist"
    // a pill's (or a circle's) radius for something `size` tall
    function round(size) {
        return geist ? Math.min(size / 2, size <= 28 ? 6 : 8) : size / 2;
    }
    // a card's radius, given the Pulsar one
    function corner(r) {
        return geist ? (r <= 3 ? r : Math.min(r, r >= 18 ? 12 : 8)) : r;
    }
    // Geist's dark palette (background-100/200, gray-100…1000, blue-700, red-900) on M3 roles
    readonly property var geistScheme: ({
            primary: "#ededed", onPrimary: "#0a0a0a",
            primaryContainer: "#2e2e2e", onPrimaryContainer: "#ededed",
            secondary: "#a1a1a1", onSecondary: "#0a0a0a",
            secondaryContainer: "#292929", onSecondaryContainer: "#ededed",
            tertiary: "#52a8ff", onTertiary: "#0a0a0a",
            tertiaryContainer: "#0a2a4f", onTertiaryContainer: "#52a8ff",
            error: "#ff6166", onError: "#0a0a0a",
            errorContainer: Qt.alpha("#ff6166", 0.16), onErrorContainer: "#ff6166",
            surface: "#0a0a0a", surfaceContainerLowest: "#000000",
            surfaceContainerLow: "#0a0a0a", surfaceContainer: "#111111",
            surfaceContainerHigh: "#1a1a1a", surfaceContainerHighest: "#1f1f1f",
            onSurface: "#ededed", onSurfaceVariant: "#a1a1a1",
            outline: "#8f8f8f", outlineVariant: "#2e2e2e"
        })
    readonly property color geistBlue: "#0070f3"
    // the racing details (the user's passions, F1 and WEC), part of the Geist style: start
    // lights in the timer's last seconds, timing-screen colours on the stopwatch's laps,
    // the chequered flag when an agent's turn is over
    readonly property bool racing: geist
    // timing screens' colours: purple = best of all, green = a personal best (better than
    // before), yellow = slower; and the start lights' red
    readonly property QtObject timing: QtObject {
        readonly property color best: "#b04aff"
        readonly property color better: "#2ecc5e"
        readonly property color slower: "#f2c230"
        readonly property color lights: "#ff2b2b"
    }

    // The wallpaper's palette as matugen made it for the desktop's apps too
    // (services/SystemColors.qml writes it; same roles, snake_case → camelCase), so the
    // shell and the apps share one palette. Until it exists, or without matugen, the
    // built-in generator above (color.js) stands in.
    property var wallpaperPalette: null
    FileView {
        path: Quickshell.statePath("colors.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text()).colors;
                const s = {};
                for (const k of Object.keys(c))
                    s[k.replace(/_([a-z])/g, (m, x) => x.toUpperCase())] = c[k].default.color;
                root.wallpaperPalette = s;
            } catch (e) {}
        }
    }

    // Tracing on M3 roles, per its style guide: base ground, elevation goes up in
    // lightness, accent = text, selection = surface2, red only for errors.
    readonly property var tracingScheme: ({
            primary: tracing.text, onPrimary: tracing.base,
            primaryContainer: tracing.surface2, onPrimaryContainer: tracing.text,
            secondary: tracing.subtext1, onSecondary: tracing.base,
            secondaryContainer: tracing.surface1, onSecondaryContainer: tracing.text,
            tertiary: tracing.subtext0, onTertiary: tracing.base,
            tertiaryContainer: tracing.surface1, onTertiaryContainer: tracing.text,
            error: tracing.red, onError: tracing.base,
            errorContainer: Qt.alpha(tracing.red, 0.16), onErrorContainer: tracing.red,
            surface: tracing.base, surfaceContainerLowest: tracing.base,
            surfaceContainerLow: tracing.mantle, surfaceContainer: tracing.mantle,
            surfaceContainerHigh: tracing.surface0, surfaceContainerHighest: tracing.surface1,
            onSurface: tracing.text, onSurfaceVariant: tracing.subtext0,
            outline: tracing.overlay1, outlineVariant: tracing.surface2
        })

    ColorQuantizer {
        id: quantizer
        // only for the fallback: with matugen's palette there is nothing to analyze
        source: root.theme === "matugen" && !root.wallpaperPalette && root.wallpaper ? "file://" + root.wallpaper.split("/").map(encodeURIComponent).join("/") : ""
        depth: 4          // 16 buckets
        rescaleSize: 96   // analyze a small copy: fast and cheap
        onColorsChanged: if (colors.length > 0) root.seed = Color.pickSeed(colors)
    }

    // Material 3 roles, straight from the scheme.
    readonly property QtObject m3: QtObject {
        readonly property color primary: root.scheme.primary
        readonly property color primaryFg: root.scheme.onPrimary
        readonly property color primaryContainer: root.scheme.primaryContainer
        readonly property color primaryContainerFg: root.scheme.onPrimaryContainer
        readonly property color secondary: root.scheme.secondary
        readonly property color secondaryFg: root.scheme.onSecondary
        readonly property color secondaryContainer: root.scheme.secondaryContainer
        readonly property color secondaryContainerFg: root.scheme.onSecondaryContainer
        readonly property color tertiary: root.scheme.tertiary
        readonly property color tertiaryFg: root.scheme.onTertiary
        readonly property color tertiaryContainer: root.scheme.tertiaryContainer
        readonly property color tertiaryContainerFg: root.scheme.onTertiaryContainer
        readonly property color error: root.scheme.error
        readonly property color errorFg: root.scheme.onError
        readonly property color errorContainer: root.scheme.errorContainer
        readonly property color errorContainerFg: root.scheme.onErrorContainer
        readonly property color surface: root.scheme.surface
        readonly property color surfaceContainerLowest: root.scheme.surfaceContainerLowest
        readonly property color surfaceContainerLow: root.scheme.surfaceContainerLow
        readonly property color surfaceContainer: root.scheme.surfaceContainer
        readonly property color surfaceContainerHigh: root.scheme.surfaceContainerHigh
        readonly property color surfaceContainerHighest: root.scheme.surfaceContainerHighest
        readonly property color surfaceFg: root.scheme.onSurface
        readonly property color surfaceVariantFg: root.scheme.onSurfaceVariant
        readonly property color outline: root.scheme.outline
        readonly property color outlineVariant: root.scheme.outlineVariant
    }

    // Generic roles used across the shell, mapped onto the scheme.
    readonly property QtObject color: QtObject {
        readonly property color surface: root.m3.surface              // bar and drawers
        readonly property color raised: root.m3.surfaceContainer      // cards inside panels
        readonly property color surfaceHi: root.m3.surfaceContainerHighest // inputs, placeholders
        readonly property color hover: root.m3.surfaceContainerHigh   // hover / pills
        readonly property color border: root.m3.outlineVariant
        readonly property color selection: root.m3.secondaryContainer

        readonly property color text: root.m3.surfaceFg
        readonly property color textSub: root.m3.surfaceFg
        readonly property color textDim: root.m3.surfaceVariantFg
        readonly property color textSubtle: root.m3.outline
        readonly property color textFaint: root.m3.outline
        readonly property color guide: root.m3.outlineVariant

        readonly property color accent: root.m3.primary
        readonly property color accentHover: root.theme === "tracing" ? root.tracing.subtext1 : Qt.lighter(root.m3.primary, 1.08)
        readonly property color accentFg: root.m3.primaryFg

        readonly property color urgent: root.m3.error
        readonly property color warning: root.theme === "tracing" ? root.tracing.amber : "#e9c27f"
        readonly property color info: root.m3.tertiary
        readonly property color success: root.theme === "tracing" ? root.tracing.green : "#9fd49c"
    }

    // Tracing (https://github.com/mathiasdavilaa/tracing-theme) v0.1.0 palette.
    readonly property QtObject tracing: QtObject {
        readonly property color base: "#000000"
        readonly property color mantle: "#0e0e0e"
        readonly property color surface0: "#171717"
        readonly property color surface1: "#222222"
        readonly property color surface2: "#2e2e2e"
        readonly property color overlay0: "#4d4d4d"
        readonly property color overlay1: "#696969"
        readonly property color overlay2: "#868686"
        readonly property color subtext0: "#ababab"
        readonly property color subtext1: "#cacaca"
        readonly property color text: "#e8e8e8"
        readonly property color red: "#e8acaa"
        readonly property color amber: "#d8b88b"
        readonly property color green: "#a0cba5"
        readonly property color sky: "#90c6e3"
    }

    // Surface parameters (inspired by saneAspect's "Bar & Island" section).
    readonly property QtObject bar: QtObject {
        readonly property int height: Settings.notchHeight // body height, also the exclusive zone
        readonly property int flare: 16         // concave corners melting the surface into the edge
        readonly property int radius: root.geist ? 12 : 22 // convex corner radius (notch/island)
        readonly property int gap: 8            // distance from the edge in island mode
        readonly property int padding: 6        // inner horizontal padding
        readonly property int spacing: 6        // space between pill groups
        readonly property int border: Settings.islandBorder ? 1 : 0 // surface border width (settings: Island border)
        readonly property int pill: 30          // height of the pill groups inside the bar
    }

    // Island stages (saneAspect): compact at rest, peek on hover, dashboard on click.
    readonly property QtObject island: QtObject {
        readonly property int compactH: Settings.notchHeight
        readonly property int peekH: 76
        readonly property int compactRadius: root.geist ? 10 : 14
        readonly property int peekRadius: root.geist ? 14 : 24
        readonly property int dashRadius: root.geist ? 20 : 32
        readonly property int pad: 14
        // a card in a bottom corner of the expanded island: concentric with the island's
        // corner (its radius minus the padding)
        readonly property int innerRadius: dashRadius - pad
    }

    // The UI language is English: dates and day/month names use this locale.
    readonly property var locale: Qt.locale("en_US")

    readonly property QtObject font: QtObject {
        readonly property string family: "Geist"
        readonly property string icons: "GeistMono Nerd Font Propo"
        readonly property string mono: "Geist Mono"   // labels and figures in the panels
        readonly property int size: 13
        readonly property int small: 12
        readonly property int icon: 15
    }
}
