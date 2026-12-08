pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// One palette for the shell and the desktop's apps (assets/system-colors.sh).
//  - Matugen theme: matugen turns the wallpaper into a palette, written to
//    statePath("colors.json"), which Appearance reads (so the shell's colors are
//    exactly the apps'); `Settings.desktopScheme` picks how strong it is (Soft,
//    Vivid, Playful) and `Settings.accentStyle` whether the primary is the image's
//    own color or Material's pastel; `Settings.oledBlack` makes the ground pure
//    black. With "Color the desktop too" (`Settings.systemColors`) the same palette
//    also renders the templates in matugen/ for kitty, niri, GTK, Zed, Vesktop, fish.
//  - Tracing theme: the apps get the fixed Tracing palette (when on); the shell
//    needs nothing (its Tracing scheme is built in).
//  - Run once each time the shell starts (something else may have rewritten the
//    files: matugen by hand, a rebuild), then on every change; `applied`
//    remembers the last one for the session. Debounced, and a change that lands
//    while matugen runs is applied after.
//  - Test instances (offscreen) never touch the user's files.
Singleton {
    id: root

    readonly property string palettePath: Quickshell.statePath("colors.json")
    readonly property bool usable: Settings.ready && Quickshell.env("QT_QPA_PLATFORM") !== "offscreen"
    readonly property bool apps: Settings.systemColors
    // what should be in place; "" = nothing to do
    readonly property string wanted: !usable ? ""
        : Appearance.theme === "matugen"
            ? (Wallpapers.currentStill ? ["wallpaper", Settings.desktopScheme, Settings.accentStyle, apps ? 1 : 0, Settings.oledBlack ? 1 : 0, Wallpapers.currentStill].join("|") : "")
            : apps ? "tracing" : ""

    property string applied: ""
    onWantedChanged: if (wanted !== "") settle.restart()
    Timer {
        id: settle
        interval: 600
        onTriggered: root.apply()
    }

    function apply() {
        if (wanted === "" || wanted === applied || proc.running)
            return;
        const target = wanted;
        const script = Quickshell.shellPath("assets/system-colors.sh");
        if (target === "tracing") {
            proc.command = [script, "tracing"];
        } else {
            const p = target.split("|");
            proc.command = [script, "wallpaper", p.slice(5).join("|"), p[1], p[2], palettePath, p[3], p[4]];
        }
        proc.target = target;
        proc.running = true;
    }

    Process {
        id: proc
        property string target
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") console.warn("system colors:", text.trim())
        }
        onExited: code => {
            if (code === 0)
                root.applied = target;
            // something changed while it ran
            if (root.wanted !== "" && root.wanted !== root.applied)
                settle.restart();
        }
    }
}
