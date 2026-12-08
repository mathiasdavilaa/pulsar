pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Synced lyrics for whatever plays (any MPRIS player), from LRCLIB (lrclib.net: free,
// no account; Spotify's own lyrics aren't in its public API). Looked up by title,
// artist and length; the LRC timestamps become `lines`, and `index` follows the
// song. The position between the players' 1 s updates is estimated from the clock,
// only while something shows the lyrics (`wanted`), so it costs nothing otherwise.
Singleton {
    id: root

    // [{ t: seconds (-1 for plain lyrics), text }]
    property var lines: []
    readonly property bool synced: lines.length > 0 && lines[0].t >= 0
    property string state: "idle" // "idle" | "loading" | "found" | "none" | "error"
    // shown somewhere (each view binds its own flag): only then is anything looked up
    property bool inPlayer: false
    property bool inLibrary: false
    readonly property bool wanted: inPlayer || inLibrary

    // the song looked up: title, artist, length (s)
    readonly property string key: Media.title && Media.artist ? [Media.title, Media.artist, Math.round(Media.length)].join("\u0001") : ""
    property string loadedKey: ""
    onKeyChanged: if (wanted) load()
    onWantedChanged: if (wanted && key !== loadedKey) load()

    // ---- the position, smooth between the player's updates ----
    property real basePos: Media.position
    property real baseAt: Date.now()
    property real now: Date.now()
    Connections {
        target: Media
        function onPositionChanged() {
            root.basePos = Media.position;
            root.baseAt = Date.now();
        }
    }
    Timer {
        interval: 100
        repeat: true
        running: root.wanted && Media.playing && root.synced
        onTriggered: root.now = Date.now()
    }
    readonly property real position: basePos + (Media.playing ? Math.max(0, now - baseAt) / 1000 : 0)
    // the line being sung (-1 before the first)
    readonly property int index: {
        if (!synced)
            return -1;
        let i = -1;
        for (let k = 0; k < lines.length; k++) {
            if (lines[k].t <= position + 0.15)
                i = k;
            else
                break;
        }
        return i;
    }
    readonly property string current: index >= 0 ? lines[index].text : ""

    function load() {
        if (!key) {
            lines = [];
            state = "idle";
            loadedKey = "";
            return;
        }
        loadedKey = key;
        state = "loading";
        lines = [];
        fetch.running = false;
        fetch.command = ["curl", "-s", "-G", "--max-time", "12",
            "-A", "Pulsar desktop shell (https://github.com/mathiasdavilaa/pulsar)",
            "--data-urlencode", "track_name=" + Media.title,
            "--data-urlencode", "artist_name=" + Media.artist,
            "--data-urlencode", "duration=" + Math.round(Media.length),
            "https://lrclib.net/api/get"];
        fetch.forKey = key;
        fetch.running = true;
    }

    // "[01:23.45] words" → { t: 83.45, text: "words" }
    function parse(d) {
        const synced = String(d?.syncedLyrics ?? "");
        if (synced) {
            const out = [];
            for (const raw of synced.split("\n")) {
                const m = raw.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s?(.*)$/);
                if (m)
                    out.push({ t: parseInt(m[1]) * 60 + parseFloat(m[2]), text: m[3].trim() });
            }
            return out;
        }
        const plain = String(d?.plainLyrics ?? "");
        return plain ? plain.split("\n").map(l => ({ t: -1, text: l.trim() })) : [];
    }

    Process {
        id: fetch
        property string forKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (fetch.forKey !== root.key)
                    return; // the song changed meanwhile
                let d = null;
                try {
                    d = JSON.parse(text);
                } catch (e) {}
                if (!d) {
                    root.state = "error";
                    return;
                }
                if (d.instrumental) {
                    root.lines = [];
                    root.state = "none";
                    return;
                }
                root.lines = root.parse(d);
                root.state = root.lines.length ? "found" : "none";
            }
        }
    }
}
