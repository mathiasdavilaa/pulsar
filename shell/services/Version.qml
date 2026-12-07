pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Which Pulsar this is: `VERSION` (the release, bumped by hand) plus the build.
// A Nix build writes `BUILD` next to it ("<commit> <date>", from the flake);
// a checkout has none, so git says which commit it's on (with "+" when edited).
Singleton {
    id: root

    readonly property string version: versionFile.text().trim() || "unknown"
    property string commit: ""
    property string date: ""
    property bool checkout: false
    // "0.1.0 · 208ab74 · 2026-12-07"
    readonly property string full: [version, commit, date].filter(s => s !== "").join(" · ")

    FileView {
        id: versionFile
        path: Quickshell.shellPath("VERSION")
    }

    FileView {
        path: Quickshell.shellPath("BUILD")
        onLoaded: {
            const p = text().trim().split(/\s+/);
            root.commit = p[0] ?? "";
            root.date = p[1] ?? "";
        }
        onLoadFailed: {
            root.checkout = true;
            git.running = true;
        }
    }

    Process {
        id: git
        command: ["git", "-C", Quickshell.shellPath(""), "log", "-1", "--format=%h %cs"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(/\s+/);
                root.commit = p[0] ?? "";
                root.date = p[1] ?? "";
                if (root.commit !== "")
                    dirty.running = true;
            }
        }
    }

    Process {
        id: dirty
        command: ["git", "-C", Quickshell.shellPath(""), "status", "--porcelain", "--", "."]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "") root.commit += "+"
        }
    }
}
