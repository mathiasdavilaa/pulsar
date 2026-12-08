pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The user's settings (the settings app edits them), saved in
// Quickshell.statePath("settings.json"). Only values live here; each part of the
// shell reads the ones it cares about. Defaults are the shell's own look and feel.
// (Focus mode stays in ShellState, which the settings app edits too.)
Singleton {
    id: root

    readonly property bool ready: file.ready

    // ---- general ----
    property alias theme: s.theme               // "tracing" | "matugen" (Appearance.theme)
    property alias systemColors: s.systemColors // the desktop's apps follow the theme (SystemColors, matugen)
    property alias desktopScheme: s.desktopScheme // matugen scheme type for the Matugen theme: tonal-spot | vibrant | expressive
    property alias accentStyle: s.accentStyle // Matugen theme's primary: "wallpaper" (the image's own color) | "material" (pastel)
    property alias oledBlack: s.oledBlack // Matugen theme: pure black ground, only the elements keep the colors
    // ---- island ----
    property alias maxPills: s.maxPills         // satellite pills at once (1–3)
    property alias shellMonitors: s.shellMonitors // the monitors the island is on, by name ([] = every one)
    // how much each pill matters to the user: -1 low, 0 normal, 1 high (PillPriority)
    property alias pillPrioMedia: s.pillPrioMedia
    property alias pillPrioTimer: s.pillPrioTimer
    property alias pillPrioAgent: s.pillPrioAgent
    property alias notchHeight: s.notchHeight   // the closed notch (26–36)
    property alias peekDelay: s.peekDelay       // ms of hover before the peek
    property alias closeDelay: s.closeDelay     // ms after the pointer leaves
    // ---- motion ----
    property alias reduceMotion: s.reduceMotion
    property alias motionScale: s.motionScale   // animation speed: 0.5 (fast) … 1.5 (slow)
    // ---- clock ----
    property alias clock24h: s.clock24h
    property alias weekStart: s.weekStart       // -1 = the locale's, 0 = Sunday, 1 = Monday
    // ---- notifications ----
    property alias toastSeconds: s.toastSeconds
    property alias notifKeepDays: s.notifKeepDays // 0 = until dismissed
    property alias criticalBreaksFocus: s.criticalBreaksFocus
    // ---- focus mode: what it does ----
    property alias focusTucksPills: s.focusTucksPills
    property alias focusHoldsNotifications: s.focusHoldsNotifications
    // ---- sounds ----
    property alias soundNotify: s.soundNotify
    property alias soundTimer: s.soundTimer
    property alias soundReminder: s.soundReminder
    // ---- agents ----
    property alias agentApprovals: s.agentApprovals // permission requests in the island
    property alias agentDoneSeconds: s.agentDoneSeconds // how long the finished message stays
    // ---- island look ----
    property alias islandBorder: s.islandBorder // the notch's 1 px outline
    // ---- media ----
    property alias mediaKeepPaused: s.mediaKeepPaused // the media pill stays while paused
    // ---- wallpaper ----
    property alias wallpaperFade: s.wallpaperFade
    property alias wallpaperTransition: s.wallpaperTransition // "wave" (left to right) | "fade" (wallpaperFade false: none at all)
    property alias videoWallpapers: s.videoWallpapers // videos in the folder can be wallpapers (they play, muted, looping)
    property alias nixosCookies: s.nixosCookies // an easter egg: every cookie becomes the NixOS snowflake
    property alias spotifyClientId: s.spotifyClientId // the Client ID of the user's own Spotify app (services/Spotify.qml)
    property alias designStyle: s.designStyle // "pulsar" | "geist" (config/Appearance.qml: shapes, palette, type)
    // ---- launcher ----
    property alias terminal: s.terminal         // runs Terminal=true apps (and Claude sign-in)
    property alias launcherLearns: s.launcherLearns // apps you use most come first
    property alias launcherSources: s.launcherSources // a badge for where each app comes from
    property alias launcherSourcesDefault: s.launcherSourcesDefault // … also for the system's own packages
    property alias launcherCalculator: s.launcherCalculator // a sum typed in the launcher gets its answer
    // the pomodoro (Timers), in minutes; a long break after every `pomoEvery` focus sessions
    property alias pomoFocus: s.pomoFocus
    property alias pomoShort: s.pomoShort
    property alias pomoLong: s.pomoLong
    property alias pomoEvery: s.pomoEvery
    // names for workspaces by position (1, 2, 3…), per monitor: { "DP-3": ["Web", …] }.
    // `workspaceNames` is the shared list from before names were per monitor: a monitor
    // with no list of its own still uses it. Shown when you switch to one. Your data,
    // not a preference: resetAll() leaves them.
    // the source of truth is this plain property, mirrored into the adapter to be saved
    // (reading an object back from the adapter right after writing it gives the old one)
    property var workspaceNamesByOutput: ({})
    property alias workspaceNames: s.workspaceNames
    property alias workspaceSwitchCookie: s.workspaceSwitchCookie // the name rolls by on a cookie when you switch

    function workspaceNamesOn(output) {
        return workspaceNamesByOutput[output] ?? workspaceNames;
    }

    // the name of a niri workspace: ours for its monitor and position, else the one
    // niri's config gives it
    function workspaceName(ws) {
        if (!ws)
            return "";
        return (workspaceNamesOn(ws.output)[ws.idx - 1] ?? "").trim() || (ws.name ?? "");
    }

    function setWorkspaceName(output, idx, name) {
        const list = workspaceNamesOn(output).slice();
        while (list.length < idx)
            list.push("");
        list[idx - 1] = name.trim();
        while (list.length > 0 && list[list.length - 1] === "")
            list.pop();
        const all = Object.assign({}, workspaceNamesByOutput);
        all[output] = list;
        workspaceNamesByOutput = all;
        s.workspaceNamesByOutput = all;
    }

    // what the time looks like everywhere
    readonly property string timeFormat: clock24h ? "HH:mm" : "h:mm AP"
    readonly property string timeFormatSeconds: clock24h ? "HH:mm:ss" : "h:mm:ss AP"

    // back to the defaults (the settings app's About page)
    function resetAll() {
        theme = "tracing";
        systemColors = true;
        desktopScheme = "vibrant";
        accentStyle = "wallpaper";
        oledBlack = false;
        maxPills = 2;
        shellMonitors = [];
        pillPrioMedia = 0;
        pillPrioTimer = 0;
        pillPrioAgent = 0;
        notchHeight = 30;
        peekDelay = 90;
        closeDelay = 380;
        reduceMotion = false;
        motionScale = 1;
        clock24h = true;
        toastSeconds = 5;
        focusTucksPills = true;
        focusHoldsNotifications = true;
        soundNotify = true;
        soundTimer = true;
        soundReminder = true;
        agentApprovals = true;
        terminal = "kitty";
        weekStart = -1;
        notifKeepDays = 0;
        criticalBreaksFocus = true;
        agentDoneSeconds = 8;
        islandBorder = true;
        mediaKeepPaused = true;
        wallpaperFade = true;
        wallpaperTransition = "wave";
        videoWallpapers = false;
        nixosCookies = false;
        designStyle = "pulsar";
        launcherLearns = true;
        launcherSources = true;
        launcherSourcesDefault = false;
        launcherCalculator = true;
        pomoFocus = 25;
        pomoShort = 5;
        pomoLong = 15;
        pomoEvery = 4;
        workspaceSwitchCookie = true;
    }

    FileView {
        id: file
        path: Quickshell.statePath("settings.json")
        watchChanges: false
        printErrors: false
        property bool ready: false
        // only after the first load, so the adapter's defaults never overwrite it
        onAdapterUpdated: if (ready) writeAdapter()
        onLoaded: {
            root.workspaceNamesByOutput = s.workspaceNamesByOutput ?? {};
            ready = true;
        }
        onLoadFailed: err => {
            ready = true;
            if (err === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: s
            property string theme: "tracing"
            property bool systemColors: true
            property string desktopScheme: "vibrant"
            property string accentStyle: "wallpaper"
            property bool oledBlack: false
            property int maxPills: 2
            property var shellMonitors: []
            property int pillPrioMedia: 0
            property int pillPrioTimer: 0
            property int pillPrioAgent: 0
            property int notchHeight: 30
            property int peekDelay: 90
            property int closeDelay: 380
            property bool reduceMotion: false
            property real motionScale: 1
            property bool clock24h: true
            property int toastSeconds: 5
            property bool focusTucksPills: true
            property bool focusHoldsNotifications: true
            property bool soundNotify: true
            property bool soundTimer: true
            property bool soundReminder: true
            property bool agentApprovals: true
            property string terminal: "kitty"
            property int weekStart: -1
            property int notifKeepDays: 0
            property bool criticalBreaksFocus: true
            property int agentDoneSeconds: 8
            property bool islandBorder: true
            property bool mediaKeepPaused: true
            property bool wallpaperFade: true
            property string wallpaperTransition: "wave"
            property bool videoWallpapers: false
            property bool nixosCookies: false
            property string spotifyClientId: ""
            property string designStyle: "pulsar"
            property bool launcherLearns: true
            property bool launcherSources: true
            property bool launcherSourcesDefault: false
            property bool launcherCalculator: true
            property int pomoFocus: 25
            property int pomoShort: 5
            property int pomoLong: 15
            property int pomoEvery: 4
            property var workspaceNames: []
            property var workspaceNamesByOutput: ({})
            property bool workspaceSwitchCookie: true
        }
    }
}
