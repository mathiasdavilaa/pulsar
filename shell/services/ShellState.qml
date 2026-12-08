pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Global shell state: which monitor has its island expanded, into which view.
// Driven from outside by `pulsar call <command> [arg]` (shell/bin/pulsar; `pulsar help`),
// which calls this file's IPC target "pulsar".
Singleton {
    id: root

    // Focus mode: the satellite pills tuck themselves away and leave only a thin arc at
    // their spot (hovering it brings the pill back out); also no notification pop-ups.
    property bool focus: false // saved in Quickshell.statePath("shell.json")
    onFocusChanged: if (stateFile.ready) saved.focus = focus


    // Output whose island is expanded ("" = none) and the view it shows:
    // "dashboard" | "media" | "wallpaper" | "launcher" | "remind" (the reminder prompt) | "session", or a panel: "sound" | "bluetooth" |
    // "power" | "network" | "clock" | "reminders" | "notifications" | "agents" | "music" (the music library, on ShellState.musicTab);
    // "settings": the settings app (from the cog in the control center);
    // "agent": the agent pill grown into its view (like "media", not a notch stage);
    // requests that take over the notch: "approval" (an agent) | "auth" (polkit) |
    // "consent" (use the Claude account? asked once)
    property string expanded: ""
    property string view: "dashboard"

    // Every panel stays open until Esc or a click outside it (ClickCatcher): the pointer
    // leaving doesn't close it. Requests that take over the notch aren't pinned, so a
    // stray click outside never dismisses them: they close through their own buttons.
    readonly property var requests: ["approval", "auth", "consent"]
    property bool pinned: false

    // Panels are a stack: opening one from another keeps the one underneath (control
    // center → settings → wallpaper picker); Esc and the back button return to it.
    // Requests never go on it or under it.
    property var stack: []
    // The settings app is a window of its own now (island/SettingsWindow.qml, floating, after
    // Umbra's), not a view in the notch: asking for "settings" opens it and lets the island go.
    property bool settingsOpen: false
    property string settingsOutput: "" // the monitor it was asked for on (the Workspaces page starts there)
    function openSettings(page) {
        if (page)
            settingsPage = page;
        settingsOutput = focusedOutput();
        settingsOpen = true;
        collapse();
    }
    function open(output, v) {
        if (v === "settings") {
            openSettings("");
            return;
        }
        // asked for on a monitor without the shell (a double-click on its desktop): where it is
        if (!hosts(output))
            output = focusedOutput();
        if (expanded === output && view !== v && !requests.includes(v) && !requests.includes(view))
            stack = stack.concat([view]);
        else if (expanded !== output || requests.includes(v))
            stack = [];
        if (expanded !== output)
            byCommand = false;
        view = v;
        expanded = output;
        pinned = !requests.includes(v);
    }
    // Opened by a command (`pulsar call`, a keybind) rather than a click: the island then
    // takes the keyboard (Island's keyboardFocus), so Esc reaches it at once; a click-
    // opened one only gets the keyboard once clicked. Lasts until the island closes.
    property bool byCommand: false
    function openByCommand(output, v) {
        open(output, v);
        byCommand = !requests.includes(v);
    }
    // kept for the pills, which open their panels the same way
    function openPinned(output, v) {
        open(output, v);
    }
    // back to the panel underneath; false when there is none
    function back(output) {
        if (expanded !== output || stack.length === 0)
            return false;
        const v = stack[stack.length - 1];
        stack = stack.slice(0, -1);
        view = v;
        pinned = !requests.includes(v);
        return true;
    }
    // Esc: back one panel (and the island closes a second later unless the pointer is
    // on it: steppedBack), or close when nothing is underneath
    signal steppedBack(string output)
    function stepBack(output) {
        if (back(output))
            steppedBack(output);
        else
            collapse();
    }

    function toggle(output, v) {
        if (!hosts(output))
            output = focusedOutput();
        if (expanded === output && view === v)
            collapse();
        else
            open(output, v);
    }

    function toggleDashboard(output) {
        toggle(output, "dashboard");
    }

    function collapse() {
        expanded = "";
        pinned = false;
        stack = [];
        byCommand = false;
        // the keyboard goes back to the monitor it was taken from (unless an app was
        // opened meanwhile: it opened where the island was, and the focus stays with it)
        if (keyboardFrom !== "")
            Niri.action("FocusMonitor", { output: keyboardFrom });
        keyboardFrom = "";
    }

    // niri gives the keyboard to a layer that takes it only on the focused monitor: what
    // takes the keyboard (the launcher, the prompts, the picker) on another monitor
    // focuses that monitor first, and collapse() gives the focus back
    property string keyboardFrom: ""
    function bringKeyboard(output) {
        const ws = Niri.workspaces.find(w => w.is_focused);
        const from = ws?.output ?? "";
        if (from === "" || from === output)
            return;
        if (keyboardFrom === "")
            keyboardFrom = from;
        Niri.action("FocusMonitor", { output: output });
    }
    // an app was opened from the island: it opened there, so the focus stays
    function keepKeyboard() {
        keyboardFrom = "";
    }

    // ---- the monitors the shell is on (Settings → Island → Monitors) ----
    // The chosen ones that are connected; none chosen means every one. When every chosen
    // monitor is gone (unplugged), the shell moves to the first one left, on its own, and
    // comes back once one returns.
    readonly property var screens: {
        const all = Quickshell.screens;
        const want = Settings.shellMonitors ?? [];
        if (!want.length)
            return all;
        const on = all.filter(s => want.includes(s.name));
        return on.length ? on : all.slice(0, 1);
    }
    readonly property var outputs: screens.map(s => s.name)
    function hosts(name) {
        return outputs.includes(name);
    }
    // an island open on a monitor that just left the set closes
    onOutputsChanged: if (expanded !== "" && !hosts(expanded)) collapse()

    // Where things open: the focused monitor when it has the shell, else the first that
    // does (so with one monitor chosen, everything opens there whatever has focus).
    function focusedOutput() {
        const ws = Niri.workspaces.find(w => w.is_focused);
        const f = ws?.output ?? "";
        return hosts(f) ? f : (outputs[0] ?? f);
    }

    // ---- the command line: `pulsar call <command> [arg]` (shell/bin/pulsar) ----
    // Every function takes one string (empty when none was given) so the wrapper can
    // call them all the same way. Views toggle on the focused monitor; "open" / "close"
    // as the argument force a side.
    function toggleView(v, arg) {
        if (v === "settings") {
            if (arg === "close" || (arg !== "open" && settingsOpen))
                settingsOpen = false;
            else
                openSettings("");
            return settingsOpen ? "open" : "closed";
        }
        const out = focusedOutput();
        const isOpen = expanded === out && view === v;
        if (arg === "close" || (arg !== "open" && isOpen))
            collapse();
        else
            openByCommand(out, v);
        return expanded === out && view === v ? "open" : "closed";
    }
    function onOff(current, arg) {
        return arg === "on" ? true : arg === "off" ? false : arg === "toggle" || arg === "" ? !current : current;
    }
    // a level argument (volume, mic): "up" / "down" step 5, "+N" / "-N" any step, a bare
    // number sets it; null when it isn't one
    function levelOf(now, a) {
        if (a === "up" || a === "down")
            return now + (a === "up" ? 5 : -5);
        if (/^[+-]\d+$/.test(a))
            return now + Number(a);
        if (/^\d+$/.test(a))
            return Number(a);
        return null;
    }
    // a duration: "5m", "90s", "1h", "1:30" (m:ss) or a bare number of minutes; -1 if not
    function durationOf(a) {
        let m = a.match(/^(\d+):([0-5]\d)$/);
        if (m)
            return (Number(m[1]) * 60 + Number(m[2])) * 1000;
        m = a.match(/^(\d+(?:\.\d+)?)\s*(h|m|min|s)?$/);
        if (!m)
            return -1;
        const unit = m[2] === "h" ? 3600 : m[2] === "s" ? 1 : 60;
        return Math.round(Number(m[1]) * unit * 1000);
    }
    // the search `pulsar call launcher <text>` opens the launcher with
    property string launcherQuery: ""
    // the settings page to open on (the launcher's "/settings" rows); the settings app takes it
    property string settingsPage: ""
    // the music library's tab ("queue" | "lyrics" | "playlists" | "foryou" | "search"), set before opening "music"
    property string musicTab: "foryou"
    readonly property var commands: ({
            launcher: "toggle the app launcher; with text, open it searching for it",
            dashboard: "toggle the control center",
            notifications: "toggle the notifications panel; clear: dismiss them all",
            agents: "toggle the agents panel",
            agent: "grow the agent pill into its view (while it shows)",
            media: "grow the media pill into the media panel (while it shows)",
            wallpaper: "toggle the wallpaper picker",
            clock: "toggle the clock panel (timer, stopwatch)",
            reminders: "toggle the reminders panel",
            sound: "toggle the sound panel",
            network: "toggle the network panel",
            bluetooth: "toggle the bluetooth panel; on | off: the adapter",
            wifi: "the Wi-Fi radio: on | off | toggle (default)",
            power: "toggle the power panel",
            settings: "toggle the settings app",
            session: "toggle the session panel (screensaver, lock, power)",
            screensaver: "start the screensaver (any input ends it)",
            lock: "lock the screen",
            suspend: "lock, then suspend",
            logout: "log out (quits niri)",
            reboot: "restart the computer",
            shutdown: "shut the computer down",
            close: "close whatever is open",
            focus: "focus mode: on | off | toggle (default)",
            theme: "colors: tracing | matugen (empty: show)",
            volume: "output volume: up | down (5 %), +N | -N, 0–100, mute (toggles); empty: show",
            mic: "microphone: up | down (5 %), +N | -N, 0–100, mute (toggles); empty: show",
            play: "the media pill's player: toggle (default) | next | prev | +N | -N (seconds) | player (switch)",
            timer: "countdown: 5m | 90s | 1h | 1:30 (set and start), +N | -N (minutes), toggle | reset; empty: show",
            stopwatch: "stopwatch: toggle (default) | lap | reset | time (show it)",
            pomodoro: "the pomodoro: start | stop | skip (to the next phase); empty: show",
            remind: "a reminder for today: [HH:mm] <text>",
            "remind-prompt": "open a prompt to write a reminder",
            brightness: "the focused monitor's brightness (DDC/CI): up | down (5 %), +N | -N, 0–100; empty: show",
            monitors: "turn the screens off (niri, like power-off-monitors) | on",
            "wallpaper-set": "set the wallpaper: <path>",
            "wallpaper-dir": "set the wallpapers folder: <path>",
            "wallpaper-get": "print the current wallpaper",
            "wallpaper-next": "the next picture in the folder",
            "wallpaper-prev": "the previous picture in the folder",
            "wallpaper-random": "a random picture from the folder",
            pills: "the pills' priority right now, and why",
            status: "print the shell's state as JSON",
            help: "list the commands"
        })

    IpcHandler {
        target: "pulsar"

        function launcher(arg: string): string {
            const a = arg.trim();
            if (a === "" || a === "open" || a === "close")
                return root.toggleView("launcher", a);
            root.launcherQuery = arg.replace(/^\s+/, ""); // (a trailing space can start a command's chip)
            root.openByCommand(root.focusedOutput(), "launcher");
            return "open";
        }
        function dashboard(arg: string): string { return root.toggleView("dashboard", arg); }
        function notifications(arg: string): string {
            if (arg === "clear") {
                Notifs.clearAll();
                return "cleared";
            }
            return root.toggleView("notifications", arg);
        }
        function agents(arg: string): string { return root.toggleView("agents", arg); }
        function agent(arg: string): string { return root.toggleView("agent", arg); }
        function media(arg: string): string { return root.toggleView("media", arg); }
        function wallpaper(arg: string): string { return root.toggleView("wallpaper", arg); }
        function clock(arg: string): string { return root.toggleView("clock", arg); }
        function reminders(arg: string): string { return root.toggleView("reminders", arg); }
        function sound(arg: string): string { return root.toggleView("sound", arg); }
        function network(arg: string): string { return root.toggleView("network", arg); }
        function bluetooth(arg: string): string {
            if (arg === "on" || arg === "off") {
                if (!Bt.available)
                    return "no bluetooth adapter";
                Bt.setEnabled(arg === "on");
                return arg;
            }
            return root.toggleView("bluetooth", arg);
        }
        function wifi(arg: string): string {
            if (!["", "on", "off", "toggle"].includes(arg))
                return "usage: wifi [on | off | toggle]";
            const on = root.onOff(Net.wifiEnabled, arg);
            Net.setWifi(on);
            return on ? "on" : "off";
        }
        function power(arg: string): string { return root.toggleView("power", arg); }
        function settings(arg: string): string { return root.toggleView("settings", arg); }
        function session(arg: string): string { return root.toggleView("session", arg); }
        function screensaver(arg: string): string {
            root.collapse();
            Session.screensaver = true;
            return "on";
        }
        function lock(arg: string): string {
            root.collapse();
            Session.lock();
            return "locked";
        }
        function suspend(arg: string): string {
            root.collapse();
            Session.suspend();
            return "suspending";
        }
        function logout(arg: string): string {
            Session.logout();
            return "logging out";
        }
        function reboot(arg: string): string {
            Session.reboot();
            return "restarting";
        }
        function shutdown(arg: string): string {
            Session.shutdown();
            return "shutting down";
        }

        // "up" / "down" step 5 %, "+N" / "-N" any step, a bare number sets it, "mute" toggles
        function volume(arg: string): string {
            const a = arg.trim();
            if (!Audio.ready)
                return "no audio output";
            if (a === "mute") {
                const muted = !Audio.muted;
                Audio.toggleMute();
                return muted ? "muted" : Math.round(Audio.volume * 100) + "%";
            }
            const now = Math.round(Audio.volume * 100);
            if (a === "")
                return Audio.muted ? "muted" : now + "%";
            const to = root.levelOf(now, a);
            if (to === null)
                return "usage: volume [up | down | +N | -N | 0-100 | mute]";
            const v = Math.max(0, Math.min(100, to));
            Audio.setVolume(v / 100); // PipeWire answers later: report what was asked
            return v + "%";
        }
        // the microphone, the same way
        function mic(arg: string): string {
            const a = arg.trim();
            if (!Audio.micReady)
                return "no microphone";
            if (a === "mute") {
                const muted = !Audio.micMuted;
                Audio.toggleMicMute();
                return muted ? "muted" : Math.round(Audio.micVolume * 100) + "%";
            }
            const now = Math.round(Audio.micVolume * 100);
            if (a === "")
                return Audio.micMuted ? "muted" : now + "%";
            const to = root.levelOf(now, a);
            if (to === null)
                return "usage: mic [up | down | +N | -N | 0-100 | mute]";
            const v = Math.max(0, Math.min(100, to));
            Audio.setMicVolume(v / 100);
            return v + "%";
        }
        // the player the media pill follows
        function play(arg: string): string {
            const a = arg.trim();
            if (!Media.active)
                return "nothing playing";
            if (a === "" || a === "toggle")
                Media.toggle();
            else if (a === "next")
                Media.next();
            else if (a === "prev" || a === "previous")
                Media.previous();
            else if (a === "player")
                Media.cycle();
            else if (/^[+-]\d+$/.test(a))
                Media.seekTo(Media.position + Number(a));
            else
                return "usage: play [toggle | next | prev | +N | -N | player]";
            return [Media.title, Media.artist].filter(s => s).join(" — ");
        }
        // the countdown: a duration sets it and starts it
        function timer(arg: string): string {
            const a = arg.trim();
            if (a === "toggle")
                Timers.toggle();
            else if (a === "reset")
                Timers.reset();
            else if (/^[+-]\d+$/.test(a))
                Timers.addMinutes(Number(a));
            else if (a !== "") {
                const ms = root.durationOf(a);
                if (ms <= 0)
                    return "usage: timer [5m | 90s | 1h | 1:30 | +N | -N | toggle | reset]";
                Timers.setMs(ms);
                Timers.toggle();
            }
            return Timers.format(Timers.remaining) + (Timers.running ? " running" : " paused");
        }
        function pomodoro(arg: string): string {
            const a = arg.trim();
            if (a === "start")
                Timers.pomodoroStart();
            else if (a === "stop")
                Timers.pomodoroStop();
            else if (a === "skip")
                Timers.pomodoroSkip();
            else if (a !== "")
                return "usage: pomodoro [start | stop | skip]";
            return Timers.pomodoro ? Timers.phaseLabel + " " + Timers.format(Timers.remaining, false) + (Timers.running ? "" : " paused") + " (" + Timers.setPosition + " of " + Settings.pomoEvery + ")" : "off";
        }
        function stopwatch(arg: string): string {
            const a = arg.trim();
            if (a === "" || a === "toggle")
                Timers.swToggle();
            else if (a === "lap")
                Timers.swLap();
            else if (a === "reset")
                Timers.swReset();
            else if (a !== "time") // not "show": `qs ipc` takes that word itself
                return "usage: stopwatch [toggle | lap | reset | time]";
            return Timers.format(Timers.elapsed) + (Timers.swRunning ? " running" : " stopped");
        }
        // "18:30 Call the dentist", or just the text (no time), for today
        function remind(arg: string): string {
            const m = arg.trim().match(/^(\d{1,2}:\d{2})\s+(.+)$/);
            const time = m ? Reminders.normTime(m[1]) : "";
            const text = (m ? m[2] : arg).trim();
            if (text === "" || time === null)
                return "usage: remind [HH:mm] <text>";
            Reminders.add(new Date(), text, time);
            return "today" + (time ? " at " + time : "") + ": " + text;
        }
        function remindPrompt(arg: string): string {
            root.openByCommand(root.focusedOutput(), "remind");
            return "open";
        }
        // the focused monitor, over DDC/CI (services/Brightness.qml)
        function brightness(arg: string): string {
            return Brightness.change(root.focusedOutput(), arg);
        }
        // niri powers the screens back on by itself at the next key press or pointer move
        function monitors(arg: string): string {
            if (arg === "on") {
                Niri.action("PowerOnMonitors");
                return "on";
            }
            Niri.action("PowerOffMonitors");
            return "off";
        }
        function close(arg: string): string {
            root.collapse();
            return "closed";
        }
        function focus(arg: string): string {
            root.focus = root.onOff(root.focus, arg);
            return root.focus ? "on" : "off";
        }
        function theme(arg: string): string {
            if (arg === "wallpaper") arg = "matugen"; // its old name
            if (arg === "tracing" || arg === "matugen")
                Appearance.theme = arg;
            return Appearance.theme;
        }
        function wallpaperSet(arg: string): string {
            if (arg)
                Wallpapers.set(Wallpapers.expand(arg));
            return Wallpapers.current;
        }
        function wallpaperDir(arg: string): string {
            if (arg)
                Wallpapers.setDirectory(arg);
            return Wallpapers.directory;
        }
        function wallpaperGet(arg: string): string {
            return Wallpapers.current;
        }
        function wallpaperNext(arg: string): string {
            return Wallpapers.step(1) || "no pictures in " + Wallpapers.directory;
        }
        function wallpaperPrev(arg: string): string {
            return Wallpapers.step(-1) || "no pictures in " + Wallpapers.directory;
        }
        function wallpaperRandom(arg: string): string {
            return Wallpapers.step(0) || "no pictures in " + Wallpapers.directory;
        }
        // the pills' priority right now, most important first, with the reasons
        function pills(arg: string): string {
            const open = k => root.expanded !== "" && root.view === k;
            return ["media", "timer", "agent"]
                .map(k => PillPriority.evaluate(k, { open: open(k), shown: false }))
                .sort((a, b) => b.score - a.score)
                .map(e => e.key.padEnd(6) + String(Math.round(e.score)).padStart(5) + "   " + e.reasons.join(", "))
                .join("\n");
        }
        function status(arg: string): string {
            return JSON.stringify({ focus: root.focus, theme: Appearance.theme,
                open: root.expanded ? root.view : "", monitor: root.expanded });
        }
        function help(arg: string): string {
            return Object.keys(root.commands).map(k => k.padEnd(15) + root.commands[k]).join("\n");
        }
    }

    // ---- what survives a restart: focus mode ----
    FileView {
        id: stateFile
        path: Quickshell.statePath("shell.json")
        watchChanges: false
        printErrors: false
        property bool ready: false
        // only after the first load, so the adapter's defaults never overwrite it
        onAdapterUpdated: if (ready) writeAdapter()
        onLoaded: {
            root.focus = saved.focus;
            ready = true;
        }
        onLoadFailed: err => {
            ready = true;
            if (err === FileViewError.FileNotFound) {
                saved.focus = root.focus;
                writeAdapter();
            }
        }

        JsonAdapter {
            id: saved
            property bool focus: false
        }
    }
}
