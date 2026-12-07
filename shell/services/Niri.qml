pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// niri state over IPC ($NIRI_SOCKET).
// `events` subscribes to the EventStream; `requests` is a persistent connection for actions.
Singleton {
    id: root

    readonly property string socketPath: Quickshell.env("NIRI_SOCKET") ?? ""

    property var workspaces: []      // sorted by output, then idx
    property var windows: ({})       // id -> window
    property var focusedWindowId: null
    property bool overviewOpen: false

    readonly property var focusedWindow: focusedWindowId !== null ? (windows[focusedWindowId] ?? null) : null

    // How niri lays out and animates its overview, read from its config (niri doesn't
    // tell over IPC where workspaces are): workspaces scaled by `zoom`, stacked with
    // a gap of a tenth of their height, the active one centred. Springs are niri's
    // {damping, stiffness}; `slowdown` stretches every animation; `animate` false
    // when animations are off. Defaults are niri's own.
    property var overviewLook: ({
            zoom: 0.5,
            slowdown: 1,
            animate: true,
            open: { damping: 1, stiffness: 800 },
            switch: { damping: 1, stiffness: 1000 }
        })

    function _parseConfig(text) {
        const num = (re, d) => {
            const m = text.match(re);
            return m ? Number(m[1]) : d;
        };
        const spring = (name, d) => {
            const m = text.match(new RegExp(name + "\\s*\\{[^}]*?spring\\s+damping-ratio=([\\d.]+)\\s+stiffness=([\\d.]+)"));
            return m ? { damping: Number(m[1]), stiffness: Number(m[2]) } : d;
        };
        overviewLook = {
            zoom: Math.max(0.0001, Math.min(0.75, num(/^\s*zoom\s+([\d.]+)/m, 0.5))),
            slowdown: Math.max(0.001, num(/^\s*slowdown\s+([\d.]+)/m, 1)),
            animate: !/animations\s*\{\s*off\b/.test(text),
            open: spring("overview-open-close", { damping: 1, stiffness: 800 }),
            switch: spring("workspace-switch", { damping: 1, stiffness: 1000 })
        };
    }

    readonly property string _configPath: Quickshell.env("NIRI_CONFIG")
        || (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/niri/config.kdl"

    // whether niri puts our overview tabs into its backdrop (the layer rule from the
    // niri colors template, or the user's own): without it the tabs' surface would be
    // drawn inside every workspace instead
    readonly property bool backdropRule: _hasRule(_mainText) || _hasRule(_colorsText)
    property string _mainText: ""
    property string _colorsText: ""
    function _hasRule(text) {
        return /match\s+namespace="\^?shell-overview-tabs\$?"[^}]*place-within-backdrop\s+true/.test(text);
    }

    FileView {
        path: root._configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root._mainText = text();
            root._parseConfig(root._mainText);
        }
    }

    // niri's colors, written by Pulsar's matugen template (it carries the layer rule)
    FileView {
        path: root._configPath.replace(/[^\/]*$/, "colors.kdl")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._colorsText = text()
        onLoadFailed: root._colorsText = ""
    }

    function workspacesOn(output) {
        return workspaces.filter(w => w.output === output);
    }

    function activeWorkspaceOn(output) {
        return workspaces.find(w => w.output === output && w.is_active) ?? null;
    }

    // Active window of the workspace visible on that monitor.
    function activeWindowOn(output) {
        const ws = activeWorkspaceOn(output);
        if (!ws || ws.active_window_id === null)
            return null;
        return windows[ws.active_window_id] ?? null;
    }

    // ---- actions ----
    function action(name, args) {
        send({ Action: { [name]: args ?? {} } });
    }

    function focusWorkspace(id) {
        action("FocusWorkspace", { reference: { Id: id } });
    }

    // Focus the neighbor (dir = ±1) of the active workspace on the given output.
    function focusWorkspaceRelative(output, dir) {
        const list = workspacesOn(output);
        const i = list.findIndex(w => w.is_active);
        const next = list[i + dir];
        if (next)
            focusWorkspace(next.id);
    }

    property var _queue: []
    function send(request) {
        const line = JSON.stringify(request) + "\n";
        if (requests.connected) {
            requests.write(line);
            requests.flush();
        } else {
            _queue.push(line);
            requests.connected = true;
        }
    }

    // ---- events ----
    function _sort(list) {
        return list.slice().sort((a, b) => a.output === b.output ? a.idx - b.idx : (a.output < b.output ? -1 : 1));
    }

    function _mapWorkspaces(fn) {
        workspaces = workspaces.map(w => fn(Object.assign({}, w)));
    }

    function handle(line) {
        let msg;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            console.warn("niri: invalid JSON", line);
            return;
        }
        const name = Object.keys(msg)[0];
        const ev = msg[name];

        switch (name) {
        case "WorkspacesChanged":
            workspaces = _sort(ev.workspaces);
            break;
        case "WorkspaceActivated": {
            const target = workspaces.find(w => w.id === ev.id);
            if (!target)
                break;
            _mapWorkspaces(w => {
                if (w.output === target.output)
                    w.is_active = w.id === ev.id;
                if (ev.focused)
                    w.is_focused = w.id === ev.id;
                return w;
            });
            break;
        }
        case "WorkspaceActiveWindowChanged":
            _mapWorkspaces(w => {
                if (w.id === ev.workspace_id)
                    w.active_window_id = ev.active_window_id;
                return w;
            });
            break;
        case "WorkspaceUrgencyChanged":
            _mapWorkspaces(w => {
                if (w.id === ev.id)
                    w.is_urgent = ev.urgent;
                return w;
            });
            break;
        case "WindowsChanged": {
            const map = {};
            let focused = null;
            for (const win of ev.windows) {
                map[win.id] = win;
                if (win.is_focused)
                    focused = win.id;
            }
            windows = map;
            focusedWindowId = focused;
            break;
        }
        case "WindowOpenedOrChanged": {
            const map = Object.assign({}, windows);
            map[ev.window.id] = ev.window;
            windows = map;
            if (ev.window.is_focused)
                focusedWindowId = ev.window.id;
            break;
        }
        case "WindowClosed": {
            const map = Object.assign({}, windows);
            delete map[ev.id];
            windows = map;
            if (focusedWindowId === ev.id)
                focusedWindowId = null;
            break;
        }
        case "WindowFocusChanged":
            focusedWindowId = ev.id;
            break;
        case "OverviewOpenedOrClosed":
            overviewOpen = ev.is_open;
            break;
        }
    }

    Socket {
        id: events
        path: root.socketPath
        connected: root.socketPath !== ""

        onConnectedChanged: {
            if (connected) {
                write('"EventStream"\n');
                flush();
            } else {
                reconnect.start();
            }
        }

        parser: SplitParser {
            // The first line is the {"Ok":"Handled"} reply; the rest are events.
            onRead: line => {
                if (!line.startsWith('{"Ok"'))
                    root.handle(line);
            }
        }
    }

    Socket {
        id: requests
        path: root.socketPath
        connected: root.socketPath !== ""

        onConnectedChanged: {
            if (connected && root._queue.length > 0) {
                for (const line of root._queue)
                    write(line);
                flush();
                root._queue = [];
            }
        }

        parser: SplitParser {
            onRead: line => {
                if (line.startsWith('{"Err"'))
                    console.warn("niri:", line);
            }
        }
    }

    Timer {
        id: reconnect
        interval: 1000
        onTriggered: {
            if (root.socketPath === "")
                return;
            if (!events.connected)
                events.connected = true;
        }
    }
}
