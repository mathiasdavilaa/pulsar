pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// A video wallpaper plays outside the shell, in mpvpaper (mpv as a layer surface): drawing
// it inside the shell, a decoder and a window per monitor on the shell's own thread,
// stalled the whole shell. mpvpaper sits on the Bottom layer (over the shell's still,
// under every window) on all monitors, decodes on the GPU, and pauses on its own when the
// wallpaper is hidden (-p). Without mpvpaper the shell plays it itself as before
// (wallpaper/VideoLayer.qml; `available`).
Singleton {
    id: root

    // the video to play: the wallpaper, when it's a video and videos are on
    readonly property string path: Settings.videoWallpapers && Wallpapers.isVideo(Wallpapers.current) ? Wallpapers.current : ""
    property bool available: false
    property bool checked: false
    // a mark on its command line, so a player left behind by a crashed shell can be found
    readonly property string mark: "pulsar-wallpaper"

    // is mpvpaper there? (and clear any player a crashed shell left behind)
    Process {
        running: true
        // (the bracket keeps the pattern from matching this very sh command)
        command: ["sh", "-c", "pkill -f -- '--title=" + root.mark.slice(0, -1) + "[" + root.mark.slice(-1) + "]' ; command -v mpvpaper"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.available = text.trim() !== "";
                root.checked = true;
            }
        }
    }

    // a new video starts once the still has swept in (the wallpaper's wave, 1.3 s)
    property string playing: ""
    onPathChanged: {
        player.running = false;
        playing = "";
        if (path !== "")
            later.restart();
    }
    onAvailableChanged: if (available && path !== "") later.restart()
    Timer {
        id: later
        interval: 1400
        onTriggered: {
            if (!root.available || root.path === "")
                return;
            root.playing = root.path;
            player.running = true;
        }
    }
    Component.onCompleted: if (path !== "") later.restart()

    Process {
        id: player
        command: ["mpvpaper", "-p", "-l", "bottom",
            "-o", "no-audio --loop-file=inf --hwdec=auto-safe --panscan=1.0 --title=" + root.mark,
            "*", root.playing]
    }
}
