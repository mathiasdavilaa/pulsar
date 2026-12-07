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
        pomodoro = false;
        running = false;
        duration = m * 60 * 1000;
        left = duration;
    }
    function setMs(ms) {
        pomodoro = false;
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
        pomodoro = false;
        running = false;
        left = duration;
    }

    // ---- pomodoro: a mode of the timer ----
    // Focus, a short break, focus, … and a long break after every `pomoEvery` focus
    // sessions (lengths in Settings, minutes). Each phase is an ordinary countdown;
    // when one ends the next starts on its own, with the timer's chime and a
    // notification. Setting a plain timer (setMinutes / setMs / reset) ends the mode.
    property bool pomodoro: false
    property string phase: "focus"   // "focus" | "short" | "long"
    property int pomoDone: 0         // focus sessions finished in this run
    readonly property string phaseLabel: phase === "focus" ? "Focus" : phase === "short" ? "Break" : "Long break"
    // which focus session of the set this is (or just was, in a break): 1 … pomoEvery
    readonly property int setPosition: phase === "long" ? Settings.pomoEvery
        : (pomoDone % Settings.pomoEvery) + (phase === "focus" ? 1 : 0)
    function phaseMs(p) {
        return (p === "focus" ? Settings.pomoFocus : p === "short" ? Settings.pomoShort : Settings.pomoLong) * 60000;
    }
    function pomodoroStart() {
        pomoDone = 0;
        startPhase("focus");
    }
    function pomodoroStop() {
        pomodoro = false;
        running = false;
        left = duration;
    }
    // on to the next phase now (the session counts only if it was a focus one)
    function pomodoroSkip() {
        if (pomodoro)
            startPhase(nextPhase(true));
    }
    function nextPhase(count) {
        if (phase !== "focus")
            return "focus";
        if (count)
            pomoDone++;
        return pomoDone > 0 && pomoDone % Settings.pomoEvery === 0 ? "long" : "short";
    }
    function startPhase(p) {
        phase = p;
        duration = phaseMs(p);
        left = duration;
        now = Date.now();
        endsAt = now + left;
        running = true;
        pomodoro = true; // (after the countdown changes, which would end the mode)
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
            if (root.running && root.endsAt <= root.now)
                root.finished();
        }
    }

    // the countdown reached zero: a pomodoro phase hands over to the next one (and
    // says so), a plain timer resets to the time it was set to
    property string doneTitle: "Time is up"
    property string doneBody: ""
    function finished() {
        if (pomodoro) {
            const was = phase;
            const next = nextPhase(true);
            doneTitle = was === "focus" ? (next === "long" ? "Time for a long break" : "Time for a break") : "Back to focus";
            doneBody = Math.round(phaseMs(next) / 60000) + " min" + (was === "focus" ? " · " + pomoDone + " focus " + (pomoDone === 1 ? "session" : "sessions") + " done" : "");
            startPhase(next);
        } else {
            running = false;
            left = duration; // back to the time it was set to
            doneTitle = "Time is up";
            doneBody = format(duration, false) + " timer finished";
        }
        done.running = true;
    }

    // ---- persistence ----
    property bool loaded: false
    // every field worth keeping, as one string: any change rewrites the file
    readonly property string snapshot: JSON.stringify([duration, endsAt, left, running, swStart, swBank, swRunning, laps, pomodoro, phase, pomoDone])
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
        saved.pomodoro = pomodoro;
        saved.phase = phase;
        saved.pomoDone = pomoDone;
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
            root.pomodoro = saved.pomodoro;
            root.phase = saved.phase || "focus";
            root.pomoDone = saved.pomoDone;
            root.now = Date.now();
            // ran out while the shell was down: say so if it was within the hour; a
            // pomodoro waits paused at its next phase (time went by without you)
            if (root.running && root.endsAt <= root.now) {
                const recent = root.now - root.endsAt < 3600000;
                root.running = false;
                if (root.pomodoro) {
                    // the next phase, set and paused (startPhase would run it)
                    const was = root.phase;
                    root.phase = root.nextPhase(true);
                    root.duration = root.phaseMs(root.phase);
                    root.doneTitle = was === "focus" ? "Time for a break" : "Back to focus";
                    root.doneBody = "Paused while Pulsar was off: start it from the clock panel";
                } else {
                    root.doneTitle = "Time is up";
                    root.doneBody = root.format(root.duration, false) + " timer finished";
                }
                root.left = root.duration;
                if (recent)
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
            property bool pomodoro: false
            property string phase: "focus"
            property int pomoDone: 0
        }
    }

    // time's up: a notification and a soft, low two-note chime (assets/timer-done.wav,
    // generated by assets/chime.pl: muffled sines at 262/196 Hz, no bright overtones)
    Process {
        id: done
        command: ["sh", "-c", "notify-send -a Shell -i alarm-clock \"$1\" \"$2\"; [ -n \"$3\" ] && pw-play \"$3\"", "sh", root.doneTitle, root.doneBody, Settings.soundTimer ? Quickshell.shellPath("assets/timer-done.wav") : ""]
    }
}
