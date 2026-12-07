pragma Singleton

import QtQuick
import Quickshell
import qs.config

// The launcher's commands: shell actions typed in its search field.
//
// A command with an argument becomes a chip in the search bar (after a screenshot the
// user liked: "Google | Search the Web"): type its word and a space (or pick its
// suggestion with Enter / Tab), and the rest of what you type is its argument; the
// answer card shows what Enter will do. One without an argument (lock, focus…) is
// simply run from its suggestion card. `danger` ones ask for a second Enter.
//
// Each command: { key, words, label, code, placeholder?, examples?, hint, arg,
// danger?, preview(text) → { title, detail } (null: nothing to do yet), run(text) }.
// To add one, add it to `list`.
Singleton {
    id: root

    function find(word) {
        const w = word.toLowerCase();
        return list.find(c => c.words.includes(w)) ?? null;
    }
    // commands whose word starts with this (2+ letters), exact matches first
    function matching(text) {
        const t = text.trim().toLowerCase();
        if (t.length < 2 || /\s/.test(t))
            return [];
        return list.filter(c => c.words.some(w => w.startsWith(t)))
            .sort((a, b) => b.words.includes(t) - a.words.includes(t));
    }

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
    // an event: "tomorrow 9:00 Dentist", "Call mom 18:30" → { day, time, text }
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
    function when(day, time) {
        return (day === 1 ? "Tomorrow" : "Today") + (time ? " at " + time : "");
    }

    readonly property var list: [
        {
            key: "event", words: ["event", "remind", "reminder"], label: "Event", code: 0xF00ED,
            arg: true, hint: "Add a reminder",
            placeholder: "What, and when (18:30, tomorrow 9am)",
            examples: ["Call mom 18:30", "tomorrow 9am Dentist", "Water the plants"],
            preview: t => {
                const e = eventOf(t);
                return e.text ? { title: e.text, detail: when(e.day, e.time) + (e.time ? " · notifies" : "") } : null;
            },
            run: t => {
                const e = eventOf(t);
                if (!e.text)
                    return false;
                const d = new Date();
                d.setDate(d.getDate() + e.day);
                Reminders.add(d, e.text, e.time);
                return true;
            }
        },
        {
            key: "timer", words: ["timer", "countdown"], label: "Timer", code: 0xF051F,
            arg: true, hint: "Start a countdown",
            placeholder: "How long (5m, 90s, 1:30, 1h)",
            examples: ["5m", "90s", "1:30", "1h"],
            preview: t => {
                const ms = ShellState.durationOf(t.trim());
                return ms > 0 ? { title: Timers.format(ms, false), detail: "Start a timer" } : null;
            },
            run: t => {
                const ms = ShellState.durationOf(t.trim());
                if (ms <= 0)
                    return false;
                Timers.setMs(ms);
                Timers.toggle();
                return true;
            }
        },
        {
            key: "pomodoro", words: ["pomodoro"], label: "Pomodoro", code: 0xF13AB,
            arg: false, hint: "",
            preview: t => Timers.pomodoro
                ? { title: "Stop the pomodoro", detail: Timers.phaseLabel + " · " + Timers.format(Timers.remaining, false) + " left" }
                : { title: "Start a pomodoro", detail: Settings.pomoFocus + " min focus, then a " + Settings.pomoShort + " min break" },
            run: t => {
                Timers.pomodoro ? Timers.pomodoroStop() : Timers.pomodoroStart();
                return true;
            }
        },
        {
            key: "web", words: ["web", "google", "g", "search"], label: "Google", code: 0xF02AD,
            arg: true, hint: "Search the Web",
            placeholder: "Search the Web",
            examples: [],
            preview: t => t.trim() ? { title: t.trim(), detail: "Search Google in your browser" } : null,
            run: t => {
                if (!t.trim())
                    return false;
                Quickshell.execDetached(["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(t.trim())]);
                return true;
            }
        },
        {
            key: "volume", words: ["volume", "vol"], label: "Volume", code: 0xF057E,
            arg: true, hint: "Set the volume",
            placeholder: "0–100, up, down, +10, mute",
            examples: ["40", "up", "+10", "mute"],
            preview: t => {
                const a = t.trim(), now = Math.round(Audio.volume * 100);
                if (a === "mute")
                    return { title: Audio.muted ? "Unmute" : "Mute", detail: "Now " + now + "%" };
                const to = ShellState.levelOf(now, a);
                return to === null ? null : { title: Math.max(0, Math.min(100, to)) + "%", detail: "Volume, now " + (Audio.muted ? "muted" : now + "%") };
            },
            run: t => {
                const a = t.trim();
                if (a === "mute") {
                    Audio.toggleMute();
                    return true;
                }
                const to = ShellState.levelOf(Math.round(Audio.volume * 100), a);
                if (to === null)
                    return false;
                Audio.setVolume(Math.max(0, Math.min(100, to)) / 100);
                return true;
            }
        },
        {
            key: "brightness", words: ["brightness", "bright"], label: "Brightness", code: 0xF00DF,
            arg: true, hint: "The focused monitor's brightness",
            placeholder: "0–100, up, down, +10",
            examples: ["60", "up", "-10"],
            preview: t => {
                const a = t.trim();
                const title = a === "up" ? "+5%" : a === "down" ? "−5%" : /^[+-]?\d+$/.test(a) ? a.replace("-", "−") + "%" : "";
                return title ? { title: title, detail: "Brightness on " + ShellState.focusedOutput() } : null;
            },
            run: t => {
                Brightness.change(ShellState.focusedOutput(), t.trim());
                return true;
            }
        },
        {
            key: "wallpaper", words: ["wallpaper", "wall"], label: "Wallpaper", code: 0xF02E9,
            arg: true, hint: "Change the wallpaper",
            placeholder: "next, prev, random, or part of a name",
            examples: ["next", "random", "sunset"],
            preview: t => {
                const a = t.trim().toLowerCase();
                if (a === "next" || a === "prev" || a === "random")
                    return { title: a[0].toUpperCase() + a.slice(1), detail: "A picture from " + Wallpapers.directory.replace(Quickshell.env("HOME"), "~") };
                const p = Wallpapers.match(a);
                return p ? { title: p.split("/").pop(), detail: "Set it as the wallpaper" } : null;
            },
            run: t => {
                const a = t.trim().toLowerCase();
                if (a === "next" || a === "prev" || a === "random")
                    return Wallpapers.step(a === "next" ? 1 : a === "prev" ? -1 : 0) !== "";
                const p = Wallpapers.match(a);
                if (p)
                    Wallpapers.set(p);
                return p !== "";
            }
        },
        // ---- no argument: run from the suggestion card ----
        {
            key: "lock", words: ["lock"], label: "Lock", code: 0xF033E, arg: false,
            preview: t => ({ title: "Lock the screen", detail: "Your password lets you back in" }),
            run: t => { Session.lock(); return true; }
        },
        {
            key: "screensaver", words: ["screensaver"], label: "Screensaver", code: 0xF1104, arg: false,
            preview: t => ({ title: "Start the screensaver", detail: "Any key or move ends it" }),
            run: t => { Session.screensaver = true; return true; }
        },
        {
            key: "suspend", words: ["suspend", "sleep"], label: "Suspend", code: 0xF0904, arg: false,
            preview: t => ({ title: "Suspend", detail: "Locks first" }),
            run: t => { Session.suspend(); return true; }
        },
        {
            key: "logout", words: ["logout", "log-out"], label: "Log out", code: 0xF0343, arg: false, danger: true,
            preview: t => ({ title: "Log out", detail: "Quits niri: unsaved work is lost" }),
            run: t => { Session.logout(); return true; }
        },
        {
            key: "reboot", words: ["reboot", "restart"], label: "Restart", code: 0xF0709, arg: false, danger: true,
            preview: t => ({ title: "Restart the computer", detail: "Unsaved work is lost" }),
            run: t => { Session.reboot(); return true; }
        },
        {
            key: "shutdown", words: ["shutdown", "poweroff", "shut-down"], label: "Shut down", code: 0xF0425, arg: false, danger: true,
            preview: t => ({ title: "Shut down the computer", detail: "Unsaved work is lost" }),
            run: t => { Session.shutdown(); return true; }
        },
        {
            key: "focus", words: ["focus", "dnd"], label: "Focus", code: 0xF05DD, arg: false,
            preview: t => ({ title: ShellState.focus ? "Turn focus mode off" : "Turn focus mode on", detail: "No pop-ups, pills away" }),
            run: t => { ShellState.focus = !ShellState.focus; return true; }
        },
        {
            key: "theme", words: ["theme", "colors"], label: "Theme", code: 0xF03D8, arg: false,
            preview: t => ({ title: Appearance.theme === "tracing" ? "Switch to Matugen colors" : "Switch to Tracing colors", detail: "Now " + (Appearance.theme === "tracing" ? "Tracing" : "Matugen") }),
            run: t => { Appearance.theme = Appearance.theme === "tracing" ? "matugen" : "tracing"; return true; }
        },
        {
            key: "settings", words: ["settings", "preferences"], label: "Settings", code: 0xF0493, arg: false, opens: true,
            preview: t => ({ title: "Open the settings", detail: "Pulsar's settings app" }),
            run: t => { ShellState.open(ShellState.focusedOutput(), "settings"); return true; }
        }
    ]
}
