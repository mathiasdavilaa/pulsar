pragma Singleton

import QtQuick
import Quickshell
import qs.config
import Quickshell.Io
import Qt.labs.folderlistmodel

// Coding agents, for the agent pill, the island's permission card and the agents panel.
// It all sets itself up:
//  - Claude Code found (~/.claude exists) → the hooks behind the pill and the
//    permission card are connected automatically (they never touch the login); a
//    manual Disconnect is remembered and respected.
//  - signed in to a Claude account (the credentials file exists: only its name is
//    looked at) → the island asks once whether to use it; only after a yes does
//    assets/claude-usage.sh read Claude Code's login to ask Anthropic for the plan
//    usage (on start, every 5 min, when the panel opens). A failed fetch keeps the
//    last numbers, marked stale.
// Choices are saved in Quickshell.statePath("agents.json").
Singleton {
    id: root

    property var claude: null      // { plan, usage } from the last good fetch
    property real fetchedAt: 0     // ms
    property bool stale: false     // the last fetch failed
    property real now: Date.now()

    // ---- connection: are this shell's hooks in Claude Code's settings? ----
    // (assets/claude-connect.sh adds or removes them; the agents panel's buttons run it)
    readonly property string claudeDir: Quickshell.env("CLAUDE_CONFIG_DIR") || Quickshell.env("HOME") + "/.claude"
    // connected = our hooks are in, and there is a status line (ours, which feeds the
    // plan usage, or one of the user's own, which we never replace)
    readonly property bool connected: settingsFile.content.includes(Quickshell.shellPath("assets/agent-hook.sh"))
        && settingsFile.content.includes("\"statusLine\"")
        && settingsFile.content.includes("TodoWrite|TaskCreate|TaskUpdate") // the task-list hook (added later)
        && settingsFile.content.includes("\"PreToolUse\"") // the activity hook (added later still)
        && !otherPulsar
    // another Pulsar's hooks are in too (an older Nix store path, a development copy):
    // Claude Code would run both (a permission request asked twice), so this one
    // connects again, which leaves only its own (claude-connect.sh)
    readonly property bool otherPulsar: {
        const mine = Quickshell.shellPath("assets/");
        const re = /"([^"]*\/assets\/agent-(?:hook|permission|statusline)\.sh)"/g;
        const text = settingsFile.content; // (no matchAll in this JS engine)
        let m;
        while ((m = re.exec(text)) !== null)
            if (!m[1].startsWith(mine))
                return true;
        return false;
    }
    property bool connecting: false
    // for the settings app (later): disconnecting is remembered and removes the hooks;
    // connecting again puts them back (while signed in)
    function connect() { prefs.hooksOptOut = false; }
    function disconnect() { prefs.hooksOptOut = true; }
    function runConnect(mode) {
        if (connector.running)
            return;
        connecting = true;
        connector.command = [Quickshell.shellPath("assets/claude-connect.sh"), mode];
        connector.running = true;
    }
    Process {
        id: connector
        onExited: {
            root.connecting = false;
            settingsFile.reload();
        }
    }
    FileView {
        id: settingsFile
        property string content: ""
        path: root.claudeDir + "/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        property bool checked: false // read (or found missing) at least once
        onLoaded: {
            content = text();
            checked = true;
        }
        onLoadFailed: {
            content = "";
            checked = true;
        }
    }

    // ---- detection: only file *names* in ~/.claude, never their contents ----
    FolderListModel {
        id: claudeFolder
        folder: "file://" + root.claudeDir
        showHidden: true
        showDirs: false
        nameFilters: [".credentials.json"]
    }
    // installed: the `claude` command is on PATH (or its folder exists)
    property bool cliFound: false
    readonly property bool installed: cliFound || claudeFolder.status === FolderListModel.Ready
    function checkCli() {
        if (!cliCheck.running)
            cliCheck.running = true;
    }
    Process {
        id: cliCheck
        running: true
        command: ["sh", "-c", "command -v claude"]
        onExited: code => root.cliFound = code === 0
    }
    // opens Claude Code in a terminal: its first run walks through signing in
    function signIn() {
        Niri.action("Spawn", { command: [Settings.terminal, "-e", "claude"] });
    }
    function openTerminal() {
        Niri.action("Spawn", { command: [Settings.terminal] });
    }
    readonly property bool signedIn: installed && claudeFolder.count > 0

    // hooks follow the account: signed in → they're put in place; signed out (or
    // disconnected in the settings, `hooksOptOut`) → they're taken out. Only once the
    // shell has settled, so a folder listing still loading never reads as "signed out".
    property bool settled: false
    Timer {
        interval: 4000
        running: true
        onTriggered: root.settled = true
    }
    readonly property bool hooksWanted: signedIn && !prefs.hooksOptOut
    // Test instances (offscreen, from a throwaway folder) never touch Claude Code's
    // settings: they would register hooks pointing at a folder that soon disappears,
    // and Claude Code then fails on them at every event.
    readonly property bool mayConnect: Quickshell.env("QT_QPA_PLATFORM") !== "offscreen"
    readonly property bool hooksInSync: !mayConnect || !(settled && prefsFile.ready && settingsFile.checked) || connecting || connected === hooksWanted
    // at most two tries per change, so a failing script can't loop
    property int syncTries: 0
    onHooksWantedChanged: syncTries = 0
    // (on the next turn of the event loop: starting the script flips `connecting`,
    // which this very binding reads)
    onHooksInSyncChanged: if (!hooksInSync && syncTries < 2) {
        syncTries++;
        const mode = hooksWanted ? "connect" : "disconnect";
        Qt.callLater(() => root.runConnect(mode));
    }

    // the account: ask once, then remember
    readonly property bool usageAllowed: prefs.usageConsent === "yes"
    onUsageAllowedChanged: if (usageAllowed) refresh()
    readonly property bool askConsent: prefsFile.ready && signedIn && prefs.usageConsent === ""
    function allowUsage() {
        prefs.usageConsent = "yes";
        refresh();
    }
    function declineUsage() {
        prefs.usageConsent = "no";
    }

    FileView {
        id: prefsFile
        path: Quickshell.statePath("agents.json")
        watchChanges: false
        printErrors: false
        // only after the first load, so the adapter's defaults never overwrite it
        onAdapterUpdated: if (prefsFile.ready) writeAdapter()
        onLoaded: {
            if (prefs.cache?.claude) {
                root.claude = prefs.cache.claude;
                root.fetchedAt = prefs.cache.fetchedAt ?? 0;
            }
            if (prefs.nextTryAt > Date.now()) {
                root.backoffMin = prefs.backoffMin || 10;
                root.waitUntil(prefs.nextTryAt);
            }
            prefsFile.ready = true;
            root.refresh();
        }
        onLoadFailed: err => {
            prefsFile.ready = true;
            if (err === FileViewError.FileNotFound)
                writeAdapter();
        }
        property bool ready: false
        JsonAdapter {
            id: prefs
            property string usageConsent: "" // "" (not asked yet) | "yes" | "no"
            property bool hooksOptOut: false
            property var cache: ({}) // { claude, fetchedAt }: the last good usage, shown at once after a restart
            property real nextTryAt: 0 // the fetch back-off survives reloads and restarts
            property int backoffMin: 10
        }
    }

    // ---- live state, fed by Claude Code's hooks (assets/agent-hook.sh, agent-permission.sh) ----
    readonly property color color: "#d97757" // Claude's mark (a hue as identity, like the semantic ones)
    // session id → { working, cwd, since, pids: [the hook's ancestors], activity, activityAt }
    property var sessions: ({})
    readonly property bool working: Object.values(sessions).some(s => s.working)
    // permission requests waiting on you, oldest first:
    // [{ id, session, tool, input, cwd, time }]
    property var pending: []
    // task lists by session (from the task tools, via the PostToolUse hook):
    // session → { cwd, items: [{ id, text, active, status }], time }. `tasks` is the
    // latest one touched: the agent pill's progress view.
    property var taskLists: ({})
    readonly property var tasks: {
        let best = null;
        for (const id of Object.keys(taskLists))
            if (!best || taskLists[id].time > best.time)
                best = taskLists[id];
        return best && best.items.length ? best : null;
    }
    function setTasks(session, list) {
        const t = Object.assign({}, taskLists);
        if (list)
            t[session] = Object.assign({ time: Date.now() }, list);
        else
            delete t[session];
        taskLists = t;
    }
    // the sessions at work, newest turn first: [{ id, cwd, since, pids, activity, … }]
    readonly property var active: Object.keys(sessions).filter(id => sessions[id].working)
        .map(id => Object.assign({ id: id }, sessions[id])).sort((a, b) => b.since - a.since)
    // when the newest turn began (the pill's clock), 0 when none is running
    readonly property real workingSince: active.length ? active[0].since : 0
    // a ticking clock for "2:14", only while something runs (the pill and the panel read it)
    property real tick: Date.now()
    Timer {
        interval: 1000
        repeat: true
        running: root.working
        onTriggered: root.tick = Date.now()
        onRunningChanged: root.tick = Date.now()
    }
    // "0:42", "12:05", "1:03:20"
    function elapsed(since) {
        if (!since)
            return "";
        const s = Math.max(0, Math.floor((tick - since) / 1000));
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60;
        const two = n => (n < 10 ? "0" : "") + n;
        return h > 0 ? h + ":" + two(m) + ":" + two(sec) : m + ":" + two(sec);
    }
    // what the agent is doing right now ("Editing Island.qml", from the PreToolUse hook):
    // the busiest session's latest, "" when it hasn't said
    readonly property string activity: {
        let best = null;
        for (const s of Object.values(sessions))
            if (s.working && s.activity && (!best || s.activityAt > best.activityAt))
                best = s;
        return best ? best.activity : "";
    }
    // a folder's name, for "shell · Done"
    function project(cwd) {
        return String(cwd ?? "").replace(/\/+$/, "").split("/").pop();
    }
    // the niri window a session runs in: the one whose process is among the hook's
    // ancestors (each terminal window here has its own process)
    function windowOf(pids) {
        if (!pids || pids.length === 0)
            return null;
        return Object.values(Niri.windows).find(w => pids.includes(w.pid)) ?? null;
    }
    // you're looking at it: its window has the keyboard
    function watching(pids) {
        const w = Niri.focusedWindow;
        return w !== null && (pids ?? []).includes(w.pid);
    }
    // back to the session's terminal (the pill's click once a turn ended)
    function goTo(pids) {
        const w = windowOf(pids);
        if (!w)
            return false;
        Niri.action("FocusWindow", { id: w.id });
        return true;
    }

    // the last turn that ended: { text, error, time, session, project, pids, quiet }.
    // Quiet when you were already looking at its terminal: the pill only nods (2 s);
    // otherwise it stays Settings.agentDoneSeconds with the project's name, chimes,
    // and a click takes you back to it.
    property var finished: null
    property bool holdFinished: false
    onHoldFinishedChanged: if (!holdFinished && finished) finishedTimer.restart()
    Timer {
        id: finishedTimer
        interval: root.finished?.quiet ? 2000 : Settings.agentDoneSeconds * 1000
        onTriggered: if (!root.holdFinished) root.finished = null
    }
    readonly property string runDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shell-agents"

    function setWorking(session, cwd, on, pids) {
        const s = Object.assign({}, sessions);
        const was = s[session];
        if (on)
            s[session] = { working: true, cwd: cwd || (was?.cwd ?? ""), since: Date.now(),
                pids: pids?.length ? pids : (was?.pids ?? []), activity: "", activityAt: 0 };
        else
            delete s[session];
        sessions = s;
    }

    // the user's answer to a request: "allow", "deny" or "terminal" (no decision: Claude
    // Code asks in the terminal as usual). The hook is polling for this file.
    function answer(id, decision) {
        const req = pending.find(p => p.id === id);
        if (!req)
            return;
        pending = pending.filter(p => p.id !== id);
        const p = writer.createObject(root, { command: ["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$3\" > \"$1/$2.answer.tmp\" && mv \"$1/$2.answer.tmp\" \"$1/$2.answer\"", "sh", runDir, id, decision] });
        p.exited.connect(() => p.destroy());
        p.running = true;
    }

    // what a request is about, in a line: the command, the file, the URL…
    // a request's process chain (sent by agent-permission.sh), else its session's
    function pidsOf(req) {
        const own = String(req?.pids ?? "").split(",").map(Number).filter(p => p > 1);
        return own.length ? own : (sessions[req?.session]?.pids ?? []);
    }
    // (tools whose input is writing, not a command or a path: shown in the text font)
    function prose(req) {
        return ["AskUserQuestion", "ExitPlanMode", "Task", "Agent"].includes(req?.tool) || !summaryPlain(req);
    }
    function summaryPlain(req) {
        const i = req?.input ?? {};
        return i.command ?? i.file_path ?? i.notebook_path ?? i.url ?? i.pattern ?? i.query ?? null;
    }
    function summary(req) {
        const i = req.input ?? {};
        const one = s => String(s ?? "").replace(/\s+/g, " ").trim();
        // a question for you: each question with its options' names (not their previews)
        if (req.tool === "AskUserQuestion" && Array.isArray(i.questions))
            return i.questions.map(q => one(q.question) + (Array.isArray(q.options) && q.options.length
                ? "\n" + q.options.map(o => "· " + one(o.label)).join("   ") : "")).join("\n\n");
        if (req.tool === "ExitPlanMode" && i.plan)
            return String(i.plan).replace(/^#+\s*/gm, "").trim();
        if ((req.tool === "Task" || req.tool === "Agent") && (i.description || i.prompt))
            return [one(i.description), one(i.prompt)].filter(s => s).join("\n");
        const plain = summaryPlain(req);
        if (plain !== null)
            return String(plain);
        // anything else: "field: value" lines, never raw JSON
        return Object.keys(i).map(k => {
            const v = i[k];
            return k + ": " + (typeof v === "string" ? one(v) : one(JSON.stringify(v)));
        }).join("\n");
    }
    function action(req) {
        if (req.tool === "AskUserQuestion")
            return (req.input?.questions?.length ?? 0) > 1 ? "ask you " + req.input.questions.length + " questions" : "ask you something";
        const verbs = { Bash: "run a command", Edit: "edit a file", MultiEdit: "edit a file", Write: "write a file",
            NotebookEdit: "edit a notebook", WebFetch: "fetch a page", WebSearch: "search the web", Read: "read a file",
            ExitPlanMode: "start on its plan", Task: "hand off a task", Agent: "hand off a task" };
        return verbs[req.tool] ?? (req.tool?.startsWith("mcp__") ? "use " + req.tool.split("__").slice(1).join(" · ") : "use " + req.tool);
    }

    Component {
        id: writer
        Process {}
    }

    // on start (and after a restart): rebuild from the files the hooks keep, so the pill
    // and any pending permission card survive, and events missed while down count
    Process {
        running: true
        command: [Quickshell.shellPath("assets/agent-state.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                let d = null;
                try {
                    d = JSON.parse(text);
                } catch (e) {
                    return;
                }
                const s = {};
                for (const id of Object.keys(d.sessions ?? {}))
                    s[id] = { working: true, cwd: "", since: d.sessions[id] * 1000 };
                root.sessions = Object.assign(s, root.sessions);
                const known = new Set(root.pending.map(p => p.id));
                const restored = (d.pending ?? []).filter(r => /^[A-Za-z0-9_-]+$/.test(r.id ?? "") && !known.has(r.id))
                    .map(r => Object.assign({ time: Date.now() }, r));
                if (restored.length)
                    root.pending = restored.concat(root.pending);
                for (const id of Object.keys(d.tasks ?? {}))
                    if (!root.taskLists[id])
                        root.setTasks(id, d.tasks[id]);
            }
        }
    }

    // qs -p shell ipc call agents …  (called by the hook scripts, not by hand)
    IpcHandler {
        target: "agents"

        // UserPromptSubmit / Stop / StopFailure / SessionEnd; `text` is, on Stop, the
        // first line of the agent's last message; `info` is { cwd, pids: "1,2,3" }
        function event(name: string, session: string, text: string, info: string): void {
            let cwd = "", pids = [];
            try {
                const i = JSON.parse(info || "{}");
                cwd = String(i.cwd ?? "");
                pids = String(i.pids ?? "").split(",").map(Number).filter(p => p > 1);
            } catch (e) {}
            const was = root.sessions[session];
            cwd = cwd || (was?.cwd ?? "");
            if (!pids.length)
                pids = was?.pids ?? [];
            root.setWorking(session, cwd, name === "UserPromptSubmit", pids);
            if (name === "UserPromptSubmit") {
                root.finished = null;
                return;
            }
            if (name === "SessionEnd")
                root.setTasks(session, null);
            root.pending = root.pending.filter(p => p.session !== session);
            if (name === "Stop" || name === "StopFailure") {
                const quiet = root.watching(pids);
                root.finished = { text: name === "StopFailure" ? "Stopped on an error" : (text || "Done"), error: name === "StopFailure",
                    time: Date.now(), session: session, project: root.project(cwd), pids: pids, quiet: quiet };
                finishedTimer.restart();
                // away from its terminal: a soft chime says it's your turn (not in focus mode)
                if (!quiet && Settings.soundNotify && !(ShellState.focus && Settings.focusHoldsNotifications))
                    Quickshell.execDetached(["pw-play", Quickshell.shellPath("assets/notify.wav")]);
            }
        }
        // a PermissionRequest: { id, session, tool, input, cwd } as JSON
        function ask(json: string): void {
            try {
                const r = JSON.parse(json);
                if (!/^[A-Za-z0-9_-]+$/.test(r.id ?? ""))
                    return; // it becomes a file name
                r.time = Date.now();
                // approvals turned off in the settings: straight back to the terminal
                if (!Settings.agentApprovals) {
                    root.pending = root.pending.concat([r]);
                    root.answer(r.id, "terminal");
                    return;
                }
                root.pending = root.pending.filter(p => p.id !== r.id).concat([r]);
                if (r.session && !root.sessions[r.session])
                    root.setWorking(r.session, r.cwd, true);
            } catch (e) {}
        }
        // the whole live state, for debugging
        function status(): string {
            return JSON.stringify({ sessions: root.sessions, working: root.working, pending: root.pending.length,
                tasks: root.tasks ? root.tasks.items.length : 0,
                finished: root.finished, connected: root.connected, signedIn: root.signedIn,
                usageAllowed: root.usageAllowed, hasUsage: root.claude !== null, lastError: root.lastError,
                retryInMin: Math.round((root.nextTryAt - Date.now()) / 60000) });
        }
        // what's waiting, for scripts and tests: [{ id, tool, cwd }]
        function pending(): string {
            return JSON.stringify(root.pending.map(p => ({ id: p.id, tool: p.tool, cwd: p.cwd })));
        }
        // what it's doing now (PreToolUse): "Editing Island.qml"
        // (sent in the background, so one can land after its turn ended: only a
        // session that's working takes it, or the pill would say "Working" forever)
        function activity(session: string, text: string): void {
            const was = root.sessions[session];
            if (!was?.working)
                return;
            const s = Object.assign({}, root.sessions);
            s[session] = Object.assign({}, was, { activity: text.slice(0, 80), activityAt: Date.now() });
            root.sessions = s;
        }
        // a session's task list changed (PostToolUse on TodoWrite / TaskCreate / TaskUpdate)
        function tasks(session: string, json: string): void {
            try {
                root.setTasks(session, JSON.parse(json));
            } catch (e) {}
        }
        // the hook gave up (timed out, or Claude Code moved on)
        function withdraw(id: string): void {
            root.pending = root.pending.filter(p => p.id !== id);
        }
    }

    // [{ name, code, detail, windows: [{ key, label, used, left (0..100), resetsAt (ms or 0), note }] }]
    readonly property var list: {
        const out = [];
        if (claude)
            out.push({ name: "Claude", code: 0xF0674, detail: detail(), windows: windows(claude.usage) });
        return out;
    }
    readonly property bool ready: list.length > 0 && list[0].windows.length > 0
    // the tightest window right now, for the peek button's ring
    readonly property real lowest: ready ? list.reduce((m, a) => a.windows.reduce((n, w) => Math.min(n, w.left), m), 100) : 100

    // The main source needs no login and no API call: Claude Code hands its status line
    // command the same plan windows (`rate_limits`), and assets/agent-statusline.sh
    // (installed by claude-connect.sh) saves them here whenever a session draws it.
    // Newer than the last fetch → used as the usage.
    FileView {
        id: limitsFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/shell-agents/claude-limits.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let d = null;
            try {
                d = JSON.parse(text());
            } catch (e) {
                return;
            }
            const at = (d?.updated ?? 0) * 1000;
            if (!d?.rate_limits || at <= root.fetchedAt)
                return;
            // into the usage endpoint's shape, so the rest reads one format
            const usage = {};
            for (const k of Object.keys(d.rate_limits)) {
                const w = d.rate_limits[k];
                if (w && typeof w.used_percentage === "number")
                    usage[k] = { utilization: w.used_percentage, resets_at: w.resets_at ? new Date(w.resets_at < 1e12 ? w.resets_at * 1000 : w.resets_at).toISOString() : null };
            }
            root.claude = { plan: root.claude?.plan ?? "", usage: usage };
            root.fetchedAt = at;
            root.stale = false;
            root.lastError = "";
            root.now = Date.now();
            prefs.cache = { claude: root.claude, fetchedAt: root.fetchedAt };
        }
    }

    // Asks for fresh usage, gently: the endpoint rate-limits hard (429s after a
    // restart-heavy day), so it skips if the last result is under 4.5 min old, never
    // asks before `nextTryAt` (set by a back-off: Retry-After, else 10 → 20 → 40 → 60
    // min), and the last good result is cached across restarts (`prefs.cache`).
    property string lastError: "" // "" | "rate-limited" | "unauthorized" | "network" | "http" | "no-login"
    property real nextTryAt: 0
    property int backoffMin: 10
    function refresh() {
        if (!usageAllowed || fetch.running || Date.now() < nextTryAt)
            return;
        if (fetchedAt && Date.now() - fetchedAt < 4.5 * 60000)
            return;
        fetch.running = true;
    }
    function waitUntil(t) {
        nextTryAt = t;
        prefs.nextTryAt = t;
        prefs.backoffMin = backoffMin;
        retryTimer.interval = Math.max(1000, t - Date.now() + 500);
        retryTimer.restart();
    }
    Timer {
        id: retryTimer
        onTriggered: root.refresh()
    }

    function detail() {
        const parts = [];
        if (claude.plan)
            parts.push(claude.plan.charAt(0).toUpperCase() + claude.plan.slice(1));
        if (fetchedAt)
            parts.push(stale ? "couldn't refresh · " + ago(fetchedAt) : ago(fetchedAt));
        return parts.join(" · ");
    }

    // the endpoint's windows: five_hour, seven_day, seven_day_<model>… (null when
    // the plan doesn't have them; the rest of its keys are other things)
    function label(key) {
        if (key === "five_hour")
            return "5 hours";
        if (key === "seven_day")
            return "Weekly";
        const s = key.replace(/^seven_day_/, "").replace(/_/g, " ");
        return s.charAt(0).toUpperCase() + s.slice(1);
    }
    function windows(u) {
        if (!u)
            return [];
        const keys = Object.keys(u).filter(k => (k === "five_hour" || k.startsWith("seven_day"))
            && u[k] && typeof u[k].utilization === "number");
        const order = k => k === "five_hour" ? 0 : k === "seven_day" ? 1 : 2;
        return keys.sort((a, b) => order(a) - order(b) || a.localeCompare(b)).map(k => {
            const w = u[k];
            const at = w.resets_at ? Date.parse(w.resets_at) : 0;
            const renewed = at > 0 && at <= now; // reset since the last fetch
            const used = renewed ? 0 : Math.max(0, Math.min(100, w.utilization_precise ?? w.utilization));
            return {
                key: k, label: label(k), used: used, left: 100 - used, resetsAt: renewed ? 0 : at,
                note: renewed ? "renewed" : at > 0 ? "in " + until(at) : used > 0 ? "" : "not started"
            };
        });
    }

    // "42 min", "3 h 5 min", "2 d 16 h"
    function until(t) {
        const m = Math.max(0, Math.round((t - now) / 60000));
        if (m < 60)
            return m + " min";
        const h = Math.floor(m / 60);
        if (h < 24)
            return h + " h" + (m % 60 ? " " + (m % 60) + " min" : "");
        return Math.floor(h / 24) + " d" + (h % 24 ? " " + (h % 24) + " h" : "");
    }
    // "just now", "4 min ago", "2 h ago"
    function ago(t) {
        const m = Math.max(0, Math.round((now - t) / 60000));
        return m < 1 ? "just now" : (m < 60 ? m + " min" : m < 1440 ? Math.floor(m / 60) + " h" : Math.floor(m / 1440) + " d") + " ago";
    }

    Process {
        id: fetch
        command: [Quickshell.shellPath("assets/claude-usage.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                let d = null;
                try {
                    d = JSON.parse(text);
                } catch (e) {}
                root.now = Date.now();
                if (d && d.usage) {
                    root.claude = { plan: d.plan, usage: d.usage };
                    root.fetchedAt = Date.now();
                    root.stale = false;
                    root.lastError = "";
                    root.backoffMin = 10;
                    prefs.cache = { claude: root.claude, fetchedAt: root.fetchedAt };
                    return;
                }
                root.stale = root.claude !== null;
                root.lastError = d?.error ?? "network";
                if (root.lastError === "rate-limited") {
                    root.waitUntil(Date.now() + Math.max((d.retryAfter ?? 0) * 1000, root.backoffMin * 60000));
                    root.backoffMin = Math.min(60, root.backoffMin * 2);
                } else {
                    root.waitUntil(Date.now() + 5 * 60000);
                }
            }
        }
    }

    // every 5 min (and once at start); the texts tick every 30 s
    Timer {
        interval: 5 * 60 * 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Timer {
        interval: 30000
        repeat: true
        running: root.claude !== null || root.lastError !== ""
        onTriggered: root.now = Date.now()
    }
}
