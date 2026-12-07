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

    // The monitors that have workspaces, in a stable order.
    readonly property var outputs: [...new Set(workspaces.map(w => w.output))].sort()

    // Send a workspace to the next monitor (a trial: right-click on a workspace dot).
    function moveWorkspaceToNextMonitor(id, from) {
        const list = outputs;
        if (list.length < 2)
            return;
        const to = list[(list.indexOf(from) + 1) % list.length];
        action("MoveWorkspaceToMonitor", { output: to, reference: { Id: id } });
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
