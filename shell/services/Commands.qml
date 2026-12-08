pragma Singleton

import QtQuick
import Quickshell
import qs.config

// The launcher's commands, behind "/" (after dux-shell and caelestia): "/" lists the
// modules, "/vo" narrows them; Enter on one fills in "/volume " and the list becomes
// its subcommands, narrowed (or given an argument) by what follows; Enter on one runs
// it. Backspace over the space goes back to the modules.
//
// A module: { key, words, label, code, hint, placeholder, items(arg) → [row] }.
// A row: { code, title, subtitle?, run() (false = nothing done), fill? (text to put in
// the field instead of running), danger? (needs a second Enter), stay? (the launcher
// stays open: it opened something else) }. `rows(text)` gives the launcher its list.
// To add a module, add it to `modules`.
Singleton {
    id: root

    // ---- what the launcher asks ----

    // the module the text is inside ("/volume …"), or null
    function moduleOf(text) {
        const m = String(text).match(/^\/(\S+)\s/);
        return m ? find(m[1]) : null;
    }
    function find(word) {
        const w = String(word).toLowerCase();
        return modules.find(m => m.words.includes(w)) ?? null;
    }
    // the rows for the launcher's list
    function rows(text) {
        const q = String(text).slice(1);
        const m = q.match(/^(\S+)\s+([\s\S]*)$/);
        const mod = m ? find(m[1]) : null;
        if (mod)
            return mod.items(m[2].trim()).map(r => Object.assign({ cmd: true, id: mod.key + ":" + r.title }, r));
        const t = q.trim().toLowerCase();
        return modules
            .filter(mod => !t || mod.words.some(w => w.startsWith(t)) || mod.label.toLowerCase().startsWith(t))
            .map(mod => ({ cmd: true, id: mod.key, code: mod.code, title: mod.label, subtitle: mod.hint, fill: "/" + mod.key + " " }));
    }

    // rows whose title starts with (or contains) the argument; all of them when empty
    function pick(list, arg) {
        const a = arg.toLowerCase();
        if (!a)
            return list;
        const starts = list.filter(r => r.title.toLowerCase().startsWith(a));
        return starts.length ? starts : list.filter(r => r.title.toLowerCase().includes(a));
    }

    // ---- helpers for the event module ----

    // "18:30", "9:05", "9h", "9am", "9:30pm" → "HH:mm"; null if not a time
    function timeOf(token) {
        const m = token.toLowerCase().match(/^(\d{1,2})(?::(\d{2}))?(h|am|pm)?$/);
        if (!m || (m[2] === undefined && m[3] === undefined))
            return null;
        let h = Number(m[1]);
        const mi = Number(m[2] ?? 0);
        if (m[3] === "pm" && h < 12)
            h += 12;
        if (m[3] === "am" && h === 12)
            h = 0;
        if (h > 23 || mi > 59)
            return null;
        return String(h).padStart(2, "0") + ":" + String(mi).padStart(2, "0");
    }
    // "tomorrow 9:00 Dentist", "Call mom 18:30" → { day, time, text }
    function eventOf(text) {
        let day = 0, time = "";
        const words = [];
        for (const w of text.trim().split(/\s+/)) {
            const lw = w.toLowerCase();
            if (lw === "tomorrow")
                day = 1;
            else if (lw === "today")
                day = 0;
            else if (time === "" && timeOf(w))
                time = timeOf(w);
            else if (w !== "")
                words.push(w);
        }
        return { day: day, time: time, text: words.join(" ") };
    }

    // a level module's rows: a typed level (40, +10, -5), else up / down / mute
    function levelRows(arg, now, set, extra, code) {
        const to = /^[+-]?\d+$/.test(arg) ? ShellState.levelOf(now, arg) : null;
        if (to !== null) {
            const v = Math.max(0, Math.min(100, to));
            return [{ code: code, title: "Set to " + v + "%", subtitle: "Now " + now + "%", run: () => set(v) }];
        }
        return pick([
            { code: 0xF0415, title: "Up", subtitle: "+5%, now " + now + "%", run: () => set(Math.min(100, now + 5)) },
            { code: 0xF0374, title: "Down", subtitle: "−5%, now " + now + "%", run: () => set(Math.max(0, now - 5)) }
        ].concat(extra ?? []), arg);
    }

    readonly property var settingsPages: [
        ["general", "General"], ["island", "Island"], ["workspaces", "Workspaces"], ["motion", "Motion"],
        ["notifications", "Notifications"], ["media", "Media"], ["launcher", "Launcher"],
        ["wallpaper", "Wallpaper"], ["agents", "Agents"], ["about", "About"]
    ]

    readonly property var modules: [
        {
            key: "session", words: ["session", "power"], label: "Session", code: 0xF0425,
            hint: "Lock, sleep, log out, restart, shut down", placeholder: "Lock, suspend, restart…",
            items: a => root.pick([
                { code: 0xF033E, title: "Lock", subtitle: "Your password lets you back in", run: () => Session.lock() },
                { code: 0xF1104, title: "Screensaver", subtitle: "Any key or move ends it", run: () => { Session.screensaver = true; } },
                { code: 0xF0904, title: "Suspend", subtitle: "Locks first", run: () => Session.suspend() },
                { code: 0xF0343, title: "Log out", subtitle: "Quits niri", danger: true, run: () => Session.logout() },
                { code: 0xF0709, title: "Restart", subtitle: "Unsaved work is lost", danger: true, run: () => Session.reboot() },
                { code: 0xF0425, title: "Shut down", subtitle: "Unsaved work is lost", danger: true, run: () => Session.shutdown() }
            ], a)
        },
        {
            key: "event", words: ["event", "remind", "reminder"], label: "Event", code: 0xF00ED,
            hint: "Add a reminder", placeholder: "What, and when (18:30, tomorrow 9am)",
            items: a => {
                const e = root.eventOf(a);
                if (!e.text)
                    return [];
                return [{
                    code: 0xF00ED, title: "Add “" + e.text + "”",
                    subtitle: (e.day === 1 ? "Tomorrow" : "Today") + (e.time ? " at " + e.time + " · notifies" : ""),
                    run: () => {
                        const d = new Date();
                        d.setDate(d.getDate() + e.day);
                        Reminders.add(d, e.text, e.time);
                    }
                }];
            }
        },
        {
            key: "timer", words: ["timer", "countdown"], label: "Timer", code: 0xF051F,
            hint: "Start a countdown", placeholder: "How long (5m, 90s, 1:30, 1h)",
            items: a => {
                const ms = a ? ShellState.durationOf(a) : -1;
                if (ms > 0)
                    return [{ code: 0xF051F, title: "Start " + Timers.format(ms, false), subtitle: "A countdown", run: () => { Timers.setMs(ms); Timers.toggle(); } }];
                const active = Timers.running || (Timers.left > 0 && Timers.left < Timers.duration);
                return root.pick((active ? [
                    { code: Timers.running ? 0xF03E4 : 0xF040A, title: Timers.running ? "Pause" : "Resume", subtitle: Timers.format(Timers.remaining, false) + " left", run: () => Timers.toggle() },
                    { code: 0xF0450, title: "Reset", subtitle: "Back to " + Timers.format(Timers.duration, false), run: () => Timers.reset() }
                ] : []).concat([1, 5, 10, 25].map(m => ({ code: 0xF051F, title: m + " min", subtitle: "Start a countdown", run: () => { Timers.setMinutes(m); Timers.toggle(); } }))), a);
            }
        },
        {
            key: "pomodoro", words: ["pomodoro", "pomo"], label: "Pomodoro", code: 0xF13AB,
            hint: Timers.pomodoro ? Timers.phaseLabel + " · " + Timers.format(Timers.remaining, false) + " left" : "Focus and breaks, on a timer",
            placeholder: "Start, stop, skip",
            items: a => root.pick(Timers.pomodoro ? [
                { code: 0xF04AD, title: "Skip", subtitle: "On to the next phase", run: () => Timers.pomodoroSkip() },
                { code: 0xF04DB, title: "Stop", subtitle: Timers.phaseLabel + " · " + Timers.format(Timers.remaining, false) + " left", run: () => Timers.pomodoroStop() }
            ] : [
                { code: 0xF040A, title: "Start", subtitle: Settings.pomoFocus + " min focus, then a " + Settings.pomoShort + " min break", run: () => Timers.pomodoroStart() }
            ], a)
        },
        {
            key: "web", words: ["web", "google", "g", "search"], label: "Google", code: 0xF02AD,
            hint: "Search the Web", placeholder: "Search the Web",
            items: a => a ? [{
                code: 0xF02AD, title: "Search for “" + a + "”", subtitle: "Google, in your browser",
                run: () => Quickshell.execDetached(["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(a)])
            }] : []
        },
        {
            key: "volume", words: ["volume", "vol"], label: "Volume", code: 0xF057E,
            hint: "Now " + (Audio.muted ? "muted" : Math.round(Audio.volume * 100) + "%"), placeholder: "Up, down, mute, or a level (40, +10)",
            items: a => root.levelRows(a, Math.round(Audio.volume * 100), v => Audio.setVolume(v / 100), [
                { code: Audio.muted ? 0xF057E : 0xF075F, title: Audio.muted ? "Unmute" : "Mute", subtitle: "The output", run: () => Audio.toggleMute() }
            ], 0xF057E)
        },
        {
            key: "brightness", words: ["brightness", "bright"], label: "Brightness", code: 0xF00DF,
            hint: "The focused monitor's", placeholder: "Up, down, or a level (60, -10)",
            items: a => {
                const out = ShellState.focusedOutput();
                if (/^[+-]?\d+$/.test(a))
                    return [{ code: 0xF00DF, title: (/^\d+$/.test(a) ? "Set to " + a : a.replace("-", "−")) + "%", subtitle: "On " + out, run: () => Brightness.change(out, a) }];
                return root.pick([
                    { code: 0xF0415, title: "Up", subtitle: "+5% on " + out, run: () => Brightness.change(out, "up") },
                    { code: 0xF0374, title: "Down", subtitle: "−5% on " + out, run: () => Brightness.change(out, "down") }
                ], a);
            }
        },
        {
            key: "wallpaper", words: ["wallpaper", "wall"], label: "Wallpaper", code: 0xF02E9,
            hint: "Change it, or pick one", placeholder: "Next, random, or part of a name",
            items: a => root.pick([
                { code: 0xF0142, title: "Next", subtitle: "The next picture in the folder", run: () => Wallpapers.step(1) !== "" },
                { code: 0xF0141, title: "Previous", subtitle: "The one before", run: () => Wallpapers.step(-1) !== "" },
                { code: 0xF049D, title: "Random", subtitle: "Any picture from the folder", run: () => Wallpapers.step(0) !== "" }
            ], a).concat(Wallpapers.pictures(a).slice(0, 40).map(p => ({
                code: 0xF02E9, title: p.name, subtitle: p.path === Wallpapers.current ? "Current" : "", run: () => Wallpapers.set(p.path)
            })))
        },
        {
            key: "theme", words: ["theme", "colors"], label: "Theme", code: 0xF03D8,
            hint: "Now " + (Appearance.theme === "tracing" ? "Tracing" : "Matugen"), placeholder: "Tracing or Matugen",
            items: a => root.pick([
                { code: 0xF03D8, title: "Tracing", subtitle: Appearance.theme === "tracing" ? "Current" : "Black and monochrome", run: () => { Appearance.theme = "tracing"; } },
                { code: 0xF03D8, title: "Matugen", subtitle: Appearance.theme === "matugen" ? "Current" : "A palette from your wallpaper", run: () => { Appearance.theme = "matugen"; } }
            ], a)
        },
        {
            key: "focus", words: ["focus", "dnd"], label: "Focus", code: 0xF05DD,
            hint: ShellState.focus ? "On: no pop-ups, pills away" : "Off", placeholder: "On or off",
            items: a => root.pick([
                { code: 0xF05DD, title: "On", subtitle: ShellState.focus ? "Current" : "No pop-ups, pills away", run: () => { ShellState.focus = true; } },
                { code: 0xF05DD, title: "Off", subtitle: !ShellState.focus ? "Current" : "Back to normal", run: () => { ShellState.focus = false; } }
            ], a)
        },
        {
            key: "settings", words: ["settings", "preferences"], label: "Settings", code: 0xF0493,
            hint: "Open a settings page", placeholder: "Which page",
            items: a => root.pick(root.settingsPages.map(p => ({
                code: 0xF0493, title: p[1], subtitle: "Settings", stay: true,
                run: () => {
                    ShellState.settingsPage = ""; // (so asking for the same page again still lands)
                    ShellState.settingsPage = p[0];
                    ShellState.open(ShellState.focusedOutput(), "settings");
                }
            })), a)
        }
    ]
}
