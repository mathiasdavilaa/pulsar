pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.config

// Wallpaper folder and current wallpaper. State is persisted to
// $XDG_STATE_HOME/quickshell/by-shell/<id>/wallpaper.json (Quickshell.statePath).
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") ?? ""

    readonly property string directory: state.directory
    readonly property string current: state.current
    readonly property alias model: folder   // roles: filePath, fileName, fileUrl
    readonly property int count: folder.count
    property string error: ""

    // ---- videos (Settings.videoWallpapers): listed with the pictures when on ----
    // A video's still (a frame from a second in, made with ffmpeg and kept in the
    // cache) stands in wherever an image is needed: the picker's thumbnail, the
    // colour palette, the lock screen, the screensaver.
    readonly property var imageExts: ["jpg", "jpeg", "png", "webp", "bmp", "avif", "jxl", "tif", "tiff"]
    readonly property var videoExts: ["mp4", "webm", "mkv", "mov"]
    function isVideo(path) {
        return videoExts.includes(String(path).split(".").pop().toLowerCase());
    }
    property var stills: ({})      // video path → its still, once made
    property var stillQueue: []
    // the image to use for a path: itself, or a video's still ("" until it's made)
    function stillOf(path) {
        if (!path || !isVideo(path))
            return path;
        if (stills[path] === undefined)
            Qt.callLater(() => root.requestStill(path)); // (not while a binding is being worked out)
        return stills[path] ?? "";
    }
    readonly property string currentStill: { stills; return stillOf(current); }
    function requestStill(path) {
        if (stills[path] !== undefined || stillQueue.includes(path))
            return;
        stillQueue = stillQueue.concat([path]);
        Qt.callLater(nextStill);
    }
    function nextStill() {
        if (stillMaker.running || stillQueue.length === 0)
            return;
        const path = stillQueue[0];
        stillMaker.path = path;
        stillMaker.out = Quickshell.cachePath("wallpaper-stills/" + Qt.md5(path) + ".jpg");
        stillMaker.command = ["sh", "-c", "mkdir -p \"$(dirname \"$2\")\" && { [ -s \"$2\" ] || ffmpeg -loglevel error -y -ss 1 -i \"$1\" -frames:v 1 -vf scale=1920:-2 \"$2\" || ffmpeg -loglevel error -y -i \"$1\" -frames:v 1 -vf scale=1920:-2 \"$2\"; }", "sh", path, stillMaker.out];
        stillMaker.running = true;
    }
    Process {
        id: stillMaker
        property string path
        property string out
        onExited: code => {
            const s = Object.assign({}, root.stills);
            s[path] = code === 0 ? out : ""; // "": no still (no ffmpeg, or not a video it can read)
            root.stills = s;
            root.stillQueue = root.stillQueue.filter(p => p !== path);
            root.nextStill();
        }
    }

    function expand(p) {
        p = (p ?? "").trim();
        if (p === "~" || p.startsWith("~/"))
            p = home + p.slice(1);
        while (p.length > 1 && p.endsWith("/"))
            p = p.slice(0, -1);
        return p;
    }

    function toUrl(path) {
        return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : "";
    }

    // Validate the folder asynchronously; only switch if it exists.
    function setDirectory(p) {
        const path = expand(p);
        if (!path.startsWith("/")) {
            error = "Use an absolute path or ~/…";
            return;
        }
        error = "";
        check.candidate = path;
        check.command = ["test", "-d", path];
        check.running = true;
    }

    function set(path) {
        if (!path || path === state.current)
            return;
        state.current = path;
    }

    // the next (dir 1) or previous (-1) picture in the folder, wrapping around; 0 = a random one
    function step(dir) {
        const n = folder.count;
        if (n === 0)
            return "";
        const i = indexOf(current);
        let j;
        if (dir === 0) {
            j = Math.floor(Math.random() * n);
            if (n > 1 && j === i)
                j = (j + 1) % n;
        } else {
            j = i < 0 ? (dir > 0 ? 0 : n - 1) : (i + dir + n) % n;
        }
        const path = folder.get(j, "filePath");
        set(path);
        return path;
    }

    // the pictures in the folder, [{ path, name }], those whose name contains `part` (all if empty)
    function pictures(part) {
        const p = String(part ?? "").trim().toLowerCase();
        const out = [];
        for (let i = 0; i < folder.count; i++) {
            const name = String(folder.get(i, "fileName"));
            if (!p || name.toLowerCase().includes(p))
                out.push({ path: folder.get(i, "filePath"), name: name });
        }
        return out;
    }

    // the first picture in the folder whose name contains this (case aside); "" if none
    function match(part) {
        const p = String(part).trim().toLowerCase();
        if (p === "")
            return "";
        for (let i = 0; i < folder.count; i++) {
            const name = String(folder.get(i, "fileName")).toLowerCase();
            if (name.includes(p))
                return folder.get(i, "filePath");
        }
        return "";
    }

    function indexOf(path) {
        for (let i = 0; i < folder.count; i++)
            if (folder.get(i, "filePath") === path)
                return i;
        return -1;
    }

    Process {
        id: check
        property string candidate: ""
        onExited: code => {
            if (code === 0) {
                state.directory = candidate;
                root.error = "";
            } else {
                root.error = "Folder not found: " + candidate;
            }
        }
    }

    FolderListModel {
        id: folder
        folder: root.toUrl(root.directory)
        showDirs: false
        showDotAndDotDot: false
        showHidden: false
        caseSensitive: false
        sortField: FolderListModel.Name
        nameFilters: root.imageExts.concat(Settings.videoWallpapers ? root.videoExts : []).map(e => "*." + e)
    }

    FileView {
        path: Quickshell.statePath("wallpaper.json")
        watchChanges: false
        printErrors: false
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: state
            property string directory: root.home + "/Pictures"
            property string current: ""
        }
    }
}
