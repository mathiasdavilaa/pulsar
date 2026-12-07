pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// The desktop follows the shell's colors: whenever the theme (Tracing or Wallpaper)
// or, in the Wallpaper theme, the wallpaper changes, assets/system-colors.sh renders
// the matugen templates (matugen/) for kitty, niri, GTK, Zed, Vesktop and fish.
// Tracing renders them with the fixed palette, Wallpaper with Material You from the
// image. Settings → General can turn it off (`systemColors`).
//  - What was last applied is remembered (`systemColorsApplied`), so a restart
//    doesn't rewrite the files (and reload kitty) for nothing.
//  - Changes are debounced, and one that lands while matugen runs is applied after.
//  - Test instances (offscreen) never touch the user's files.
Singleton {
    id: root

    readonly property bool enabled: Settings.ready && Settings.systemColors
        && Quickshell.env("QT_QPA_PLATFORM") !== "offscreen"
    // "tracing" or "wallpaper:<path>"; "" = nothing to do
    readonly property string wanted: !enabled ? ""
        : Appearance.theme === "wallpaper" ? (Wallpapers.current ? "wallpaper:" + Wallpapers.current : "")
        : "tracing"

    onWantedChanged: if (wanted !== "") settle.restart()
    Timer {
        id: settle
        interval: 600
        onTriggered: root.apply()
    }

    function apply() {
        if (wanted === "" || wanted === Settings.systemColorsApplied || proc.running)
            return;
        const target = wanted;
        proc.target = target;
        proc.command = target === "tracing"
            ? [Quickshell.shellPath("assets/system-colors.sh"), "tracing"]
            : [Quickshell.shellPath("assets/system-colors.sh"), "wallpaper", target.slice("wallpaper:".length)];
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
                Settings.systemColorsApplied = target;
            // something changed while it ran
            if (root.wanted !== "" && root.wanted !== Settings.systemColorsApplied)
                settle.restart();
        }
    }
}
