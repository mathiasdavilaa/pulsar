pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Which Pulsar this is: `VERSION` (the number, bumped with every update) plus the build.
// A Nix build writes `BUILD` next to it ("<commit> <date>", from the flake);
// a checkout has none, so git says which commit it's on (and whether it was edited).
Singleton {
    id: root

    readonly property string version: versionFile.text().trim() || "unknown"
    property string commit: ""
    property string date: ""
    property bool checkout: false
    property bool edited: false  // a checkout with uncommitted changes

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
            onStreamFinished: root.edited = text.trim() !== ""
        }
    }
}
