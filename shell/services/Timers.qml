pragma Singleton

import QtQuick
import Quickshell
import qs.config
import Quickshell.Io

// Countdown timer and stopwatch for the clock panel. They live here so they keep
// running while the panel is closed. Both are anchored to wall-clock time (the
// timer to when it ends, the stopwatch to when it started) and saved in
// Quickshell.statePath("timers.json"), so a shell restart doesn't lose them; a
// timer that ran out while the shell was down still notifies (if within the hour).
// The tick only runs while one of them is running.
Singleton {
    id: root

    property real now: Date.now()

    // ---- timer ----
    property real duration: 5 * 60 * 1000 // ms
    property real endsAt: 0               // when running
    property real left: duration          // when paused
    property bool running: false
    readonly property real remaining: running ? Math.max(0, endsAt - now) : left
    readonly property real progress: duration > 0 ? 1 - remaining / duration : 0

    function setMinutes(m) {
        running = false;
        duration = m * 60 * 1000;
        left = duration;
    }
    function setMs(ms) {
        running = false;
        duration = ms;
        left = ms;
    }
    function addMinutes(m) {
        if (running)
            endsAt += m * 60 * 1000;
        else
            left = Math.max(0, left + m * 60 * 1000);
        duration = Math.max(duration, remaining);
    }
    function toggle() {
        if (running) {
            left = Math.max(0, endsAt - Date.now());
            running = false;
        } else if (left > 0) {
            now = Date.now();
            endsAt = now + left;
            running = true;
        }
    }
    function reset() {
        running = false;
        left = duration;
    }

    // ---- stopwatch ----
    property real swStart: 0  // when running
    property real swBank: 0   // ms gathered before the last start
    property bool swRunning: false
    property var laps: []     // ms, newest first
    readonly property real elapsed: swBank + (swRunning ? now - swStart : 0)

    function swToggle() {
        if (swRunning) {
            swBank += Date.now() - swStart;
            swRunning = false;
        } else {
            now = Date.now();
            swStart = now;
            swRunning = true;
        }
    }
    function swLap() {
        if (swRunning || swBank > 0)
            laps = [elapsed].concat(laps).slice(0, 20);
    }
    function swReset() {
        swRunning = false;
        swBank = 0;
        laps = [];
    }

    // ms -> "4:59" / "1:02:03"; with `cs`, hundredths too ("0:07.42")
    function format(ms, cs) {
        ms = Math.max(0, ms);
        const s = Math.floor(ms / 1000);
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const ss = String(s % 60).padStart(2, "0");
        let out = h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + ss : m + ":" + ss;
        if (cs)
            out += "." + String(Math.floor(ms % 1000 / 10)).padStart(2, "0");
        return out;
    }

    Timer {
        interval: root.swRunning ? 47 : 250
        repeat: true
        running: root.running || root.swRunning
        onTriggered: {
            root.now = Date.now();
            if (root.running && root.endsAt <= root.now) {
                root.running = false;
                root.left = root.duration; // back to the time it was set to
                done.running = true;
            }
        }
    }

    // ---- persistence ----
    property bool loaded: false
    // every field worth keeping, as one string: any change rewrites the file
    readonly property string snapshot: JSON.stringify([duration, endsAt, left, running, swStart, swBank, swRunning, laps])
    onSnapshotChanged: if (loaded) persist()
    function persist() {
        saved.duration = duration;
        saved.endsAt = endsAt;
        saved.left = left;
        saved.running = running;
        saved.swStart = swStart;
        saved.swBank = swBank;
        saved.swRunning = swRunning;
        saved.laps = laps;
    }

    FileView {
        path: Quickshell.statePath("timers.json")
        watchChanges: false
        printErrors: false
        blockLoading: true // tiny file: have it before anything can start a timer
        // only after the first load: the adapter's own defaults must not overwrite the file
        onAdapterUpdated: if (root.loaded) writeAdapter()
        onLoadFailed: err => {
            // first run: save whatever we have now, never the defaults over it
            root.loaded = true;
            if (err === FileViewError.FileNotFound) {
                root.persist();
                writeAdapter();
            }
        }
        onLoaded: {
            root.duration = saved.duration;
            root.endsAt = saved.endsAt;
            root.left = saved.left;
            root.running = saved.running;
            root.swStart = saved.swStart;
            root.swBank = saved.swBank;
            root.swRunning = saved.swRunning;
            root.laps = saved.laps ?? [];
            root.now = Date.now();
            // ran out while the shell was down
            if (root.running && root.endsAt <= root.now) {
                root.running = false;
                root.left = root.duration; // back to the time it was set to
                if (root.now - root.endsAt < 3600000)
                    done.running = true;
            }
            root.loaded = true;
        }

        JsonAdapter {
            id: saved
            property real duration: 5 * 60 * 1000
            property real endsAt: 0
            property real left: 5 * 60 * 1000
            property bool running: false
            property real swStart: 0
            property real swBank: 0
            property bool swRunning: false
            property var laps: []
        }
    }

    // time's up: a notification and a soft, low two-note chime (assets/timer-done.wav,
    // generated by assets/chime.pl: muffled sines at 262/196 Hz, no bright overtones)
    Process {
        id: done
        command: ["sh", "-c", "notify-send -a Shell -i alarm-clock 'Time is up' \"$1 timer finished\"; [ -n \"$2\" ] && pw-play \"$2\"", "sh", root.format(root.duration, false), Settings.soundTimer ? Quickshell.shellPath("assets/timer-done.wav") : ""]
    }
}
