pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Global shell state: the layout mode and which monitor has its island expanded,
// into which view.
// Driven from outside by `pulsar call <command> [arg]` (shell/bin/pulsar; `pulsar help`),
// which calls this file's IPC target "pulsar".
Singleton {
    id: root

    // "notch": the island at the top that grows in stages (saneAspect)
    // "bar":    a full-width bar; expanding morphs it into the island
    property string mode: "notch"
    readonly property var modes: ["notch", "bar"]
    // saved in the settings (Settings.layout): restored once they load, written back on change
    readonly property bool settingsReady: Settings.ready
    onSettingsReadyChanged: if (settingsReady) mode = Settings.layout
    onModeChanged: if (settingsReady) Settings.layout = mode

    // Focus mode: the satellite pills tuck themselves away and leave only a thin arc at
    // their spot (hovering it brings the pill back out); also no notification pop-ups.
    property bool focus: false // saved in Quickshell.statePath("shell.json")
    onFocusChanged: if (stateFile.ready) saved.focus = focus


    // Output whose island is expanded ("" = none) and the view it shows:
    // "dashboard" | "media" | "wallpaper" | "launcher", or a panel: "sound" | "bluetooth" |
    // "power" | "network" | "clock" | "reminders" | "notifications" | "agents";
    // "settings": the settings app (from the cog in the control center);
    // "agent": the agent pill grown into its view (like "media", not a notch stage);
    // requests that take over the notch: "approval" (an agent) | "auth" (polkit) |
    // "consent" (use the Claude account? asked once)
    property string expanded: ""
    property string view: "dashboard"

    function open(output, v) {
        view = v;
        expanded = output;
        pinned = false;
    }
    // A panel opened from a pill stays until a click outside it (ClickCatcher) or Esc:
    // the pointer leaving doesn't close it.
    property bool pinned: false
    function openPinned(output, v) {
        open(output, v);
        pinned = true;
    }

    function toggle(output, v) {
        if (expanded === output && view === v)
            expanded = "";
        else
            open(output, v);
    }

    function toggleDashboard(output) {
        toggle(output, "dashboard");
    }

    function collapse() {
        expanded = "";
        pinned = false;
    }

    function focusedOutput() {
        const ws = Niri.workspaces.find(w => w.is_focused);
        return ws?.output ?? Quickshell.screens[0]?.name ?? "";
    }

    // ---- the command line: `pulsar call <command> [arg]` (shell/bin/pulsar) ----
    // Every function takes one string (empty when none was given) so the wrapper can
    // call them all the same way. Views toggle on the focused monitor; "open" / "close"
    // as the argument force a side.
    function toggleView(v, arg) {
        const out = focusedOutput();
        const isOpen = expanded === out && view === v;
        if (arg === "close" || (arg !== "open" && isOpen))
            collapse();
        else
            open(out, v);
        return expanded === out && view === v ? "open" : "closed";
    }
    function onOff(current, arg) {
        return arg === "on" ? true : arg === "off" ? false : arg === "toggle" || arg === "" ? !current : current;
    }
    readonly property var commands: ({
            launcher: "toggle the app launcher",
            dashboard: "toggle the control center",
            notifications: "toggle the notifications panel",
            agents: "toggle the agents panel",
            agent: "grow the agent pill into its view (while it shows)",
            media: "grow the media pill into the media panel (while it shows)",
            wallpaper: "toggle the wallpaper picker",
            clock: "toggle the clock panel (timer, stopwatch)",
            reminders: "toggle the reminders panel",
            sound: "toggle the sound panel",
            network: "toggle the network panel",
            bluetooth: "toggle the bluetooth panel",
            power: "toggle the power panel",
            settings: "toggle the settings app",
            close: "close whatever is open",
            focus: "focus mode: on | off | toggle (default)",
            mode: "layout: notch | bar | toggle (default)",
            theme: "colors: tracing | wallpaper (empty: show)",
            "wallpaper-set": "set the wallpaper: <path>",
            "wallpaper-dir": "set the wallpapers folder: <path>",
            "wallpaper-get": "print the current wallpaper",
            pills: "the pills' priority right now, and why",
            status: "print the shell's state as JSON",
            help: "list the commands"
        })

    IpcHandler {
        target: "pulsar"

        function launcher(arg: string): string { return root.toggleView("launcher", arg); }
        function dashboard(arg: string): string { return root.toggleView("dashboard", arg); }
        function notifications(arg: string): string { return root.toggleView("notifications", arg); }
        function agents(arg: string): string { return root.toggleView("agents", arg); }
        function agent(arg: string): string { return root.toggleView("agent", arg); }
        function media(arg: string): string { return root.toggleView("media", arg); }
        function wallpaper(arg: string): string { return root.toggleView("wallpaper", arg); }
        function clock(arg: string): string { return root.toggleView("clock", arg); }
        function reminders(arg: string): string { return root.toggleView("reminders", arg); }
        function sound(arg: string): string { return root.toggleView("sound", arg); }
        function network(arg: string): string { return root.toggleView("network", arg); }
        function bluetooth(arg: string): string { return root.toggleView("bluetooth", arg); }
        function power(arg: string): string { return root.toggleView("power", arg); }
        function settings(arg: string): string { return root.toggleView("settings", arg); }

        function close(arg: string): string {
            root.collapse();
            return "closed";
        }
        function focus(arg: string): string {
            root.focus = root.onOff(root.focus, arg);
            return root.focus ? "on" : "off";
        }
        function mode(arg: string): string {
            if (root.modes.includes(arg))
                root.mode = arg;
            else if (arg === "toggle" || arg === "")
                root.mode = root.mode === "notch" ? "bar" : "notch";
            return root.mode;
        }
        function theme(arg: string): string {
            if (arg === "tracing" || arg === "wallpaper")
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
            return JSON.stringify({ mode: root.mode, focus: root.focus, theme: Appearance.theme,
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
