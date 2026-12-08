pragma Singleton

import QtQuick
import Quickshell
import qs.config

// The launcher's commands, behind "/" (after dux-shell and caelestia): "/" lists the
// modules and the session's actions (lock, suspend, restart…, run straight from the
// list), "/ti" narrows them; Enter on a module fills in "/time " and the list becomes its
// subcommands, narrowed (or given an argument) by what follows; Enter on one runs it.
// A module may run something itself instead (Wallpaper opens the picker). Backspace
// over the space goes back to the modules.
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
        const mod = m ? find(m[1]) : null;
        return mod && mod.items ? mod : null; // (a module that runs something itself has no list)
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
        if (mod && mod.items)
            return mod.items(m[2].trim()).map(r => Object.assign({ cmd: true, id: mod.key + ":" + r.title }, r));
        const t = q.trim().toLowerCase();
        const mods = modules
            .filter(mod => !t || mod.words.some(w => w.startsWith(t)) || mod.label.toLowerCase().startsWith(t))
            .map(mod => mod.run
                ? { cmd: true, id: mod.key, code: mod.code, title: mod.label, subtitle: mod.hint, run: mod.run, stay: mod.stay === true }
                : { cmd: true, id: mod.key, code: mod.code, title: mod.label, subtitle: mod.hint, fill: "/" + mod.key + " " });
        // the session's actions live in their own category, but a typed name finds them
        // straight away (/lo → Lock, Log out), first; the dangerous ones still ask twice
        if (!t)
            return mods;
        const acts = sessionRows(t).map(r => Object.assign({ cmd: true, id: "session:" + r.title }, r));
        return acts.concat(mods);
    }
    function sessionRows(arg) {
        const a = arg.toLowerCase();
        return session.filter(r => !a || r.title.toLowerCase().startsWith(a) || (r.words ?? []).some(w => w.startsWith(a)));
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

    readonly property var settingsPages: [
        ["general", "General"], ["island", "Island"], ["workspaces", "Workspaces"], ["motion", "Motion"],
        ["notifications", "Notifications"], ["media", "Media"], ["launcher", "Launcher"],
        ["wallpaper", "Wallpaper"], ["agents", "Agents"], ["about", "About"]
    ]

    // the session's actions, right in the "/" list (no module to open first)
    readonly property var session: [
        { code: 0xF033E, title: "Lock", subtitle: "Your password lets you back in", words: ["lock"], run: () => Session.lock() },
        { code: 0xF1104, title: "Screensaver", subtitle: "Any key or move ends it", words: ["screensaver", "saver"], run: () => { Session.screensaver = true; } },
        { code: 0xF0904, title: "Suspend", subtitle: "Locks first", words: ["suspend", "sleep"], run: () => Session.suspend() },
        { code: 0xF0343, title: "Log out", subtitle: "Quits niri", words: ["logout", "log out", "exit"], danger: true, run: () => Session.logout() },
        { code: 0xF0709, title: "Restart", subtitle: "Unsaved work is lost", words: ["restart", "reboot"], danger: true, run: () => Session.reboot() },
        { code: 0xF0425, title: "Shut down", subtitle: "Unsaved work is lost", words: ["shutdown", "shut down", "power off", "poweroff"], danger: true, run: () => Session.shutdown() }
    ]

    readonly property var modules: [
        {
            // the session's actions (also found straight from the list by name)
            key: "session", words: ["session", "power", "system"],
            label: "Session", code: 0xF0425, hint: "Lock, Suspend, Restart…",
            items: arg => root.sessionRows(arg)
        },
        {
            // timers, the pomodoro and reminders, together
            key: "time", words: ["time", "timer", "countdown", "pomodoro", "pomo", "event", "remind", "reminder"],
            label: "Time", code: 0xF051F,
            hint: Timers.pomodoro ? Timers.phaseLabel + " · " + Timers.format(Timers.remaining, false) + " left"
                : Timers.running ? "Timer · " + Timers.format(Timers.remaining, false) + " left" : "Timers, the pomodoro and reminders",
            placeholder: "A length (5m, 1:30), pomodoro, or a reminder (Call mom 18:30)",
            items: a => {
                const out = [];
                // a length: start a countdown
                const ms = a ? ShellState.durationOf(a) : -1;
                if (ms > 0)
                    out.push({ code: 0xF051F, title: "Start " + Timers.format(ms, false), subtitle: "A countdown", run: () => { Timers.setMs(ms); Timers.toggle(); } });
                // the countdown running, the pomodoro, the presets
                const active = Timers.running || (Timers.left > 0 && Timers.left < Timers.duration);
                const picked = root.pick((active && !Timers.pomodoro ? [
                    { code: Timers.running ? 0xF03E4 : 0xF040A, title: Timers.running ? "Pause" : "Resume", subtitle: Timers.format(Timers.remaining, false) + " left", run: () => Timers.toggle() },
                    { code: 0xF0450, title: "Reset", subtitle: "Back to " + Timers.format(Timers.duration, false), run: () => Timers.reset() }
                ] : []).concat(Timers.pomodoro ? [
                    { code: 0xF04AD, title: "Skip phase", subtitle: "Pomodoro · on to the next phase", run: () => Timers.pomodoroSkip() },
                    { code: 0xF04DB, title: "Stop pomodoro", subtitle: Timers.phaseLabel + " · " + Timers.format(Timers.remaining, false) + " left", run: () => Timers.pomodoroStop() }
                ] : [
                    { code: 0xF13AB, title: "Pomodoro", subtitle: Settings.pomoFocus + " min focus, then a " + Settings.pomoShort + " min break", run: () => Timers.pomodoroStart() }
                ]).concat([1, 5, 10, 25].map(m => ({ code: 0xF051F, title: m + " min", subtitle: "Start a countdown", run: () => { Timers.setMinutes(m); Timers.toggle(); } }))), a);
                // anything else typed: a reminder (today, or "tomorrow"; a time makes it notify)
                const e = root.eventOf(a);
                const ev = e.text ? [{
                    code: 0xF00ED, title: "Remind me: “" + e.text + "”",
                    subtitle: (e.day === 1 ? "Tomorrow" : "Today") + (e.time ? " at " + e.time + " · notifies" : ""),
                    run: () => {
                        const d = new Date();
                        d.setDate(d.getDate() + e.day);
                        Reminders.add(d, e.text, e.time);
                    }
                }] : [];
                // a time in it, or nothing else fits: the reminder comes first
                if (ev.length && (e.time || (ms <= 0 && picked.length === 0)))
                    return ev.concat(out, picked);
                return out.concat(picked, ms > 0 ? [] : ev);
            }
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
            // opens the wallpaper picker (where the theme lives too)
            key: "wallpaper", words: ["wallpaper", "wall", "theme", "colors"], label: "Wallpaper", code: 0xF02E9,
            hint: "Pick one, and the colors", stay: true,
            run: () => ShellState.open(ShellState.focusedOutput(), "wallpaper")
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
