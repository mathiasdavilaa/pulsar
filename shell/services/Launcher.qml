pragma Singleton

import QtQuick
import Quickshell
import qs.config
import Quickshell.Io

// App launcher logic: search over the desktop entries, launch through niri (so
// apps don't belong to the shell and survive its restarts), and how often each
// app was launched, the aliases and the hidden apps (Quickshell.statePath("launcher.json")), which orders the list
// when the search is empty and breaks ties when it isn't.
Singleton {
    id: root

    readonly property string terminal: Settings.terminal // for Terminal=true entries

    // visible apps, A→Z (not the ones the user hid)
    readonly property var apps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && !hidden.includes(e.id))
        .sort((a, b) => displayName(a).localeCompare(displayName(b)))

    property var usage: ({})   // entry id → launches
    property var aliases: ({}) // entry id → the name the user gave it
    property var hidden: []    // entry ids the user hid from the launcher (Settings → Launcher brings them back)

    // the hidden apps that still exist, A→Z (for the settings list)
    readonly property var hiddenApps: DesktopEntries.applications.values
        .filter(e => hidden.includes(e.id))
        .sort((a, b) => displayName(a).localeCompare(displayName(b)))
    function hide(e) {
        if (!e || hidden.includes(e.id))
            return;
        hidden = hidden.concat([e.id]);
        saved.hidden = hidden;
    }
    function unhide(id) {
        hidden = hidden.filter(h => h !== id);
        saved.hidden = hidden;
    }

    // ---- where each app comes from (the row's source badge) ----
    // assets/app-sources.sh maps desktop ids to nix, flatpak, steam, appimage, snap,
    // local or the distro's package manager; rerun whenever the apps change. Until
    // it answers, the Exec line gives the obvious ones.
    property var sources: ({})
    property string distro: ""
    onAppsChanged: sourcesProc.running = true
    Component.onCompleted: sourcesProc.running = true
    // the system's own package manager (nix on NixOS, else the distro's): its apps
    // show a badge only when the settings ask for it (`launcherSourcesDefault`)
    readonly property string nativeSource: distro === "nixos" ? "nix" : distro
    function sourceOf(e) {
        const s = sources[e.id];
        if (s)
            return s;
        const x = e.execString ?? "";
        return x.includes("steam://rungameid") ? "steam" : x.includes("flatpak run") ? "flatpak" : /\.appimage/i.test(x) ? "appimage" : "";
    }
    // a source's badge: a Nerd Font logo and its name (none for local entries)
    readonly property var sourceInfo: ({
            nix: { code: 0xF313, label: "Nix" },
            flatpak: { shape: "flatpak", label: "Flatpak" }, // drawn: components/FlatpakMark.qml
            steam: { code: 0xF04D3, label: "Steam" },
            appimage: { code: 0xF03D7, label: "AppImage" },
            snap: { code: 0xF01A7, label: "Snap" },
            arch: { code: 0xF303, label: "pacman" },
            endeavouros: { code: 0xF303, label: "pacman" },
            manjaro: { code: 0xF312, label: "pacman" },
            debian: { code: 0xF306, label: "apt" },
            ubuntu: { code: 0xF31B, label: "apt" },
            linuxmint: { code: 0xF30E, label: "apt" },
            pop: { code: 0xF32A, label: "apt" },
            fedora: { code: 0xF30A, label: "dnf" },
            opensuse: { code: 0xF314, label: "zypper" },
            "opensuse-tumbleweed": { code: 0xF314, label: "zypper" },
            gentoo: { code: 0xF30D, label: "portage" },
            void: { code: 0xF32E, label: "xbps" },
            alpine: { code: 0xF300, label: "apk" },
            system: { code: 0xF01A7, label: "System" }
        })
    function badgeOf(e) {
        if (!e)
            return null;
        const s = sourceOf(e);
        if (s === nativeSource && !Settings.launcherSourcesDefault)
            return null;
        return sourceInfo[s] ?? null;
    }
    Process {
        id: sourcesProc
        command: [Quickshell.shellPath("assets/app-sources.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    root.distro = d.distro ?? "";
                    root.sources = d.apps ?? {};
                } catch (e) {}
            }
        }
    }

    // what the launcher calls an app: its alias, else its own name
    function displayName(e) {
        return aliases[e.id] || e.name;
    }
    // "" (or the app's own name) removes the alias
    function setAlias(e, name) {
        name = String(name).trim();
        const a = Object.assign({}, aliases);
        if (!name || name === e.name)
            delete a[e.id];
        else
            a[e.id] = name;
        aliases = a;
        saved.aliases = a;
    }

    // Ranked matches. Empty query: most used first, then A→Z.
    function search(query) {
        const q = String(query).trim().toLowerCase();
        const used = e => Settings.launcherLearns ? usage[e.id] ?? 0 : 0;
        if (!q)
            return apps.slice().sort((a, b) => used(b) - used(a) || displayName(a).localeCompare(displayName(b)));
        const scored = [];
        for (const e of apps) {
            const s = score(e, q);
            if (s > 0)
                scored.push({ e: e, s: s + Math.min(used(e), 20) * 0.5 });
        }
        return scored.sort((a, b) => b.s - a.s || displayName(a.e).localeCompare(displayName(b.e))).map(x => x.e);
    }

    // name prefix > word prefix > in the name > generic name / keywords > the rest;
    // also accepts the query's letters in order ("ffx" → Firefox). The name is the
    // alias when there is one; the original name still matches, as an "extra".
    function score(e, q) {
        const name = displayName(e).toLowerCase();
        if (name === q)
            return 100;
        if (name.startsWith(q))
            return 80;
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q)))
            return 60;
        if (name.includes(q))
            return 45;
        const extra = [e.name, e.genericName, (e.keywords ?? []).join(" "), e.comment, e.id].join(" ").toLowerCase();
        if (extra.includes(q))
            return 25;
        let i = 0;
        for (const c of name)
            if (c === q[i])
                i++;
        return i === q.length ? 10 : 0;
    }

    function launch(e) {
        if (!e)
            return;
        let cmd = e.command && e.command.length ? e.command : ["sh", "-c", e.execString];
        // Steam already running: NixOS's steam runs in a sandbox that can't see the running
        // one, so a second `steam` tries to start another, finds the lock and quits without a
        // word (no window). Hand the request to the running Steam through its pipe instead:
        // its window ("steam://open/main"), or the game's steam:// link.
        if (cmd[0] === "steam") {
            const url = cmd.slice(1).find(a => a.startsWith("steam://")) ?? "steam://open/main";
            cmd = ["sh", "-c", 'd="$HOME/.steam"; if [ -p "$d/steam.pipe" ] && kill -0 "$(cat "$d/steam.pid" 2>/dev/null)" 2>/dev/null; '
                + 'then timeout 3 sh -c \'printf "%s %s\\n" "$HOME/.local/share/Steam/steamrt64/steam" "$1" > "$HOME/.steam/steam.pipe"\' _ "$1"; '
                + 'else shift; exec "$@"; fi', "_", url].concat(cmd);
        }
        console.info("launcher: open", e.id, JSON.stringify(cmd)); // (a trace when an app seems not to open)
        ShellState.keepKeyboard(); // (it opens on the island's monitor; the focus stays there)
        Niri.action("Spawn", { command: e.runInTerminal ? [terminal, "-e"].concat(cmd) : cmd });
        const u = Object.assign({}, usage);
        u[e.id] = (u[e.id] ?? 0) + 1;
        usage = u;
        saved.usage = u;
    }

    FileView {
        path: Quickshell.statePath("launcher.json")
        watchChanges: false
        printErrors: false
        property bool ready: false
        // only after the first load, so the adapter's defaults never overwrite it
        onAdapterUpdated: if (ready) writeAdapter()
        onLoaded: {
            root.usage = saved.usage ?? {};
            root.aliases = saved.aliases ?? {};
            root.hidden = saved.hidden ?? [];
            ready = true;
        }
        onLoadFailed: err => {
            ready = true;
            if (err === FileViewError.FileNotFound) {
                saved.usage = root.usage;
                saved.aliases = root.aliases;
                saved.hidden = root.hidden;
                writeAdapter();
            }
        }

        JsonAdapter {
            id: saved
            property var usage: ({})
            property var aliases: ({})
            property var hidden: []
        }
    }
}
