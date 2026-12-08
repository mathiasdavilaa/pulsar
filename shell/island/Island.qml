import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.config
import qs.components
import qs.services

// One per monitor: the island (saneAspect's notch, Zenith touches, Tracing colors).
// Stages: compact at rest → peek on hover → an expanded view on click
// ("dashboard", "media" or "wallpaper", from ShellState.view).
// Leaving the island with the pointer collapses it (except the
// wallpaper picker, which closes with Esc or its × button).
PanelWindow {
    id: win

    required property ShellScreen modelData
    readonly property string output: modelData.name
    readonly property bool expanded: ShellState.expanded === output
    property bool peeking: false
    property bool touched: false // pointer entered since the island expanded

    // The media panel grows out of the satellite itself; the notch stays closed.
    readonly property bool mediaOpen: expanded && ShellState.view === "media"
    // The agent panel grows out of the agent pill the same way.
    readonly property bool agentOpen: expanded && ShellState.view === "agent"

    // The satellite stays out while media plays or is paused, and for 1 s after it
    // stops or its player goes away, so it doesn't flicker between tracks.
    property bool mediaShown: false
    // (with "keep paused" off in the settings, only while it plays)
    readonly property bool mediaWanted: Settings.mediaKeepPaused ? Media.present : Media.playing
    Component.onCompleted: {
        mediaShown = mediaWanted;
        timerShown = timersActive;
        agentShown = agentActive;
    }
    onMediaWantedChanged: {
        if (mediaWanted) {
            mediaGrace.stop();
            mediaShown = true;
        } else {
            mediaGrace.restart();
        }
    }
    Timer {
        id: mediaGrace
        interval: 1000
        onTriggered: win.mediaShown = false
    }

    readonly property string stage: expanded && !mediaOpen && !agentOpen ? ShellState.view : toast ? "toast" : peeking ? "peek" : "compact"
    readonly property int pad: Appearance.island.pad
    // the expanded views, by ShellState.view (see CLAUDE.md, "Adding a view")
    readonly property var views: ({
            dashboard: dash,
            wallpaper: wall,
            sound: soundPanel,
            bluetooth: btPanel,
            power: powerPanel,
            network: netPanel,
            clock: clockPanel,
            reminders: remPanel,
            launcher: launcherView,
            remind: remindPrompt,
            session: sessionPanel,
            notifications: notifPanel,
            music: musicView,
            toast: toastView,
            agents: agentsPanel,
            approval: approvalView,
            auth: authView,
            consent: consentView
        })
    readonly property Item expandedView: views[stage] ?? null

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    // tall enough for the tallest view (every expanded view must be listed here)
    implicitHeight: Math.max(dash.implicitHeight, soundPanel.implicitHeight, btPanel.implicitHeight,
        powerPanel.implicitHeight, netPanel.implicitHeight, clockPanel.implicitHeight, remPanel.implicitHeight,
        launcherView.implicitHeight, remindPrompt.implicitHeight, sessionPanel.implicitHeight, notifPanel.implicitHeight, toastView.implicitHeight, agentsPanel.implicitHeight, approvalView.implicitHeight, authView.implicitHeight, consentView.implicitHeight,
        media.implicitHeight, wall.implicitHeight, musicView.implicitHeight) + pad * 2 + Appearance.bar.flare + 4
    exclusiveZone: Appearance.island.compactH
    color: "transparent"

    WlrLayershell.namespace: "shell-island"
    // open, it goes over fullscreen apps too (niri draws those over the Top layer); at
    // rest it stays under them, so a game or a film in fullscreen has the screen
    WlrLayershell.layer: expanded ? WlrLayer.Overlay : WlrLayer.Top
    // the launcher, the reminder prompt, the password prompt and anything a command
    // opened (so Esc works without a click: ShellState.byCommand) take the keyboard
    // outright; other expanded views only on demand (once clicked)
    WlrLayershell.keyboardFocus: stage === "launcher" || stage === "remind" || stage === "auth" || stage === "wallpaper"
        || (expanded && ShellState.byCommand) ? WlrKeyboardFocus.Exclusive
        : expanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Only the island, the satellite pills and (in focus mode) the
    // crescents take input.
    mask: Region {
        item: surface.body
        Region { item: mediaSat.t > 0.5 ? mediaSat.pill : null; intersection: Intersection.Combine }
        Region { item: mediaSat.zoneVisible ? mediaSat.crescentZone : null; intersection: Intersection.Combine }
        Region { item: timerSat.t > 0.5 ? timerSat.pill : null; intersection: Intersection.Combine }
        Region { item: timerSat.zoneVisible ? timerSat.crescentZone : null; intersection: Intersection.Combine }
        Region { item: agentSat.t > 0.5 ? agentSat.pill : null; intersection: Intersection.Combine }
        Region { item: agentSat.zoneVisible ? agentSat.crescentZone : null; intersection: Intersection.Combine }
    }

    // Typing in the shell (a text field, or anything that says `typing: true`, like
    // the timer's time editor) holds the expanded island open, wherever the
    // pointer is. Esc stops typing (see `body`). After that only Esc closes it, until
    // the pointer comes back in: leaving re-arms only once it has entered again.
    readonly property Item focusItem: body.Window.activeFocusItem
    readonly property bool typing: expanded && focusItem !== null
        && (focusItem.typing === true || focusItem.cursorPosition !== undefined)
    onTypingChanged: if (!typing) {
        leave.stop();
        touched = hover.hovered || (mediaOpen && mediaSat.hovered) || (agentOpen && agentSat.hovered);
    }

    // Pointer over the notch or the satellite/media panel.
    function pointerChanged() {
        if (hover.hovered || mediaSat.hovered || timerSat.hovered || agentSat.hovered) {
            leave.stop();
            // only the notch itself (or the media pill while it *is* the open panel) arms
            // the pointer-close: crossing a satellite on the way in must not
            if (hover.hovered || (mediaOpen && mediaSat.hovered) || (agentOpen && agentSat.hovered))
                touched = true;
            // not over a notification card: closing it must not drop into peek
            if (hover.hovered && !expanded && !toast)
                enter.restart();
        } else {
            enter.stop();
            leave.restart();
        }
    }

    onMediaOpenChanged: {
        if (mediaOpen) {
            touched = mediaSat.hovered;
            keys.forceActiveFocus();
        }
    }
    onAgentOpenChanged: {
        if (agentOpen) {
            touched = agentSat.hovered;
            keys.forceActiveFocus();
        }
    }

    onStageChanged: {
        if (!expanded || mediaOpen || agentOpen)
            return;
        touched = hover.hovered;
        // the views that take the keyboard get it whichever monitor has the focus
        if (["launcher", "remind", "wallpaper", "auth"].includes(stage))
            ShellState.bringKeyboard(output);
        if (stage === "wallpaper") {
            wall.reset();
            wall.keyTarget.forceActiveFocus();
        } else if (stage === "launcher") {
            launcherView.reset(); // focuses its search field
        } else if (stage === "remind") {
            remindPrompt.reset(); // focuses its text field
        } else if (stage === "auth") {
            authView.reset(); // focuses the password field
        } else {
            keys.forceActiveFocus();
        }
    }

    // ================= satellite pills: slots and priority =================
    // Pills ride beside the notch, at most `maxPills` at a time (settings: 1–3).
    // Each candidate's importance comes from PillPriority (weighted criteria: in use,
    // needs you, urgency, activity, freshness, the user's preference, stability);
    // the most important ones get the slots, the first on the side it
    // prefers, the next on the side left over, so a more important pill takes the
    // place of a less important one. A pill that loses its slot tucks back into
    // the notch; one that changes sides tucks in first, then comes out on the other.
    readonly property int maxPills: Settings.maxPills // 2 by default (settings app: 1–3)
    // focus mode tucks the pills away (unless turned off in the settings)
    readonly property bool focusTucks: ShellState.focus && Settings.focusTucksPills
    readonly property var pillCandidates: [
        { key: "media", active: mediaShown || mediaOpen, prefer: "left",
          score: PillPriority.score("media", { open: mediaOpen, shown: mediaSat.t > 0.5 }) },
        { key: "timer", active: timerShown, prefer: "right",
          score: PillPriority.score("timer", { open: false, shown: timerSat.t > 0.5 }) },
        { key: "agent", active: agentShown, prefer: "right",
          score: PillPriority.score("agent", { open: agentOpen, shown: agentSat.t > 0.5 }) }
    ]
    // key → "left" | "right" for the pills that got a slot
    readonly property var slots: {
        const ranked = pillCandidates.filter(c => c.active).sort((a, b) => b.score - a.score).slice(0, maxPills);
        const out = {};
        const taken = {};
        for (const c of ranked) {
            const s = !taken[c.prefer] ? c.prefer : c.prefer === "left" ? "right" : "left";
            if (taken[s])
                continue;
            taken[s] = true;
            out[c.key] = s;
        }
        return out;
    }

    // timers: started and not reset (paused included); back in 1 s after they stop
    readonly property bool timersActive: Timers.running || (Timers.left > 0 && Timers.left < Timers.duration)
        || Timers.swRunning || Timers.swBank > 0
    property bool timerShown: false
    onTimersActiveChanged: {
        if (timersActive) {
            timerGrace.stop();
            timerShown = true;
        } else {
            timerGrace.restart();
        }
    }
    Timer {
        id: timerGrace
        interval: 1000
        onTriggered: win.timerShown = false
    }

    // an agent working, waiting on you, or just finished (its message shows for a
    // few seconds); back in 1 s after that
    readonly property bool agentActive: agentOpen || Agents.working || Agents.pending.length > 0 || Agents.finished !== null
    property bool agentShown: false
    onAgentActiveChanged: {
        if (agentActive) {
            agentGrace.stop();
            agentShown = true;
        } else {
            agentGrace.restart();
        }
    }
    Timer {
        id: agentGrace
        interval: 1000
        onTriggered: win.agentShown = false
    }

    // ---- media: grows into the media panel on click ----
    Satellite {
        id: mediaSat
        surface: surface
        side: win.slots.media ?? at
        wanted: win.slots.media !== undefined
        tucked: win.focusTucks
        pillW: mediaPill.naturalWidth
        opened: win.mediaOpen
        openW: media.implicitWidth + win.pad * 2
        openH: media.implicitHeight + win.pad * 2
        onHoverMoved: win.pointerChanged()

        MediaPill {
            id: mediaPill
            anchors.fill: parent
            cornerRadius: mediaSat.cornerRadius
            contentOpacity: mediaSat.contentOpacity
            borderOpacity: mediaSat.borderOpacity
            onActivated: if (!win.mediaOpen) ShellState.openPinned(win.output, "media")
        }
        // the media panel lives inside the satellite, over the pill, and fades in as it grows
        MediaView {
            id: media
            output: win.output
            x: win.pad
            y: win.pad
            opacity: mediaSat.smooth(0.5, 1, mediaSat.o)
            visible: opacity > 0.01
        }
    }

    // ---- timer / stopwatch ----
    Satellite {
        id: timerSat
        surface: surface
        side: win.slots.timer ?? at
        wanted: win.slots.timer !== undefined
        tucked: win.focusTucks
        pillW: timerPill.naturalWidth
        onHoverMoved: win.pointerChanged()

        TimerPill {
            id: timerPill
            anchors.fill: parent
            // opens the clock panel (timer and stopwatch), pinned like the others
            onClicked: ShellState.openPinned(win.output, "clock")
            cornerRadius: timerSat.cornerRadius
            contentOpacity: timerSat.contentOpacity
            borderOpacity: timerSat.borderOpacity
        }
    }

    // ---- agent working / needing you ----
    Satellite {
        id: agentSat
        surface: surface
        side: win.slots.agent ?? at
        wanted: win.slots.agent !== undefined
        // a request waiting on you shows even in focus mode
        tucked: win.focusTucks && Agents.pending.length === 0
        pillW: agentPill.naturalWidth
        opened: win.agentOpen
        openW: agentView.implicitWidth + win.pad * 2
        openH: agentView.implicitHeight + win.pad * 2
        onHoverMoved: win.pointerChanged()

        AgentPill {
            id: agentPill
            anchors.fill: parent
            cornerRadius: agentSat.cornerRadius
            contentOpacity: agentSat.contentOpacity
            borderOpacity: agentSat.borderOpacity
            // a request waiting → its card; a turn just ended → back to its terminal;
            // otherwise the pill grows into the agent view
            onActivated: {
                if (Agents.pending.length > 0)
                    ShellState.open(win.output, "approval");
                else if (agentPill.done && Agents.goTo(Agents.finished.pids))
                    Agents.finished = null;
                else if (!win.agentOpen)
                    ShellState.openPinned(win.output, "agent");
            }
        }
        // what the pill grows into: the task's progress, or the plan usage
        AgentView {
            id: agentView
            x: win.pad
            y: win.pad
            opacity: agentSat.smooth(0.5, 1, agentSat.o)
            visible: opacity > 0.01
        }
    }

    // ================= requests: agent permissions, system authorization =================
    // An agent's permission request opens its card on the focused monitor when the
    // island is free (otherwise the agent pill says "Needs you"); a system
    // authorization request opens over anything. Each closes when answered.
    Connections {
        target: Agents
        function onPendingChanged() {
            if (Agents.pending.length > 0 && ShellState.expanded === "" && win.output === ShellState.focusedOutput())
                ShellState.open(win.output, "approval");
            else if (Agents.pending.length === 0 && win.stage === "approval")
                ShellState.collapse();
        }
    }
    // the one-time "use your Claude account?" question, once the island is free
    readonly property bool consentDue: Agents.askConsent && ShellState.expanded === "" && win.output === ShellState.focusedOutput()
    onConsentDueChanged: if (consentDue) consentDelay.restart()
    Timer {
        id: consentDelay
        interval: 1500 // let the shell settle after start
        onTriggered: if (win.consentDue) ShellState.open(win.output, "consent")
    }
    Connections {
        target: Agents
        function onAskConsentChanged() {
            if (!Agents.askConsent && win.stage === "consent")
                ShellState.collapse();
        }
    }
    Connections {
        target: Auth
        function onActiveChanged() {
            if (Auth.active && win.output === ShellState.focusedOutput())
                ShellState.open(win.output, "auth");
            else if (!Auth.active && win.stage === "auth")
                ShellState.collapse();
        }
    }

    // ================= notification pop-up =================
    // A new notification turns the notch (on the focused monitor, unless it's already
    // expanded or in focus mode) into a card for Settings.toastSeconds, longer for a
    // long text (reading time, up to 4 s more); hovering holds it, critical ones stay
    // until handled, a click opens the notifications panel and a right-click puts the
    // card away. A burst doesn't trample itself: another from the same app replaces
    // the card in place ("+N" counts them), one from another app waits its turn (at
    // most 3 wait; the oldest gives way), and while others wait a card gives way
    // after 2.5 s.
    property var toast: null
    property int toastMore: 0   // how many more the card on show stands for (same app)
    property var toastQueue: [] // other apps' notifications waiting their turn
    function sameApp(a, b) {
        return a && b && String(a.desktopEntry || a.appName) === String(b.desktopEntry || b.appName);
    }
    function showToast(n) {
        toastMore = 0;
        toast = n;
        toastClock.restart();
    }
    Connections {
        target: Notifs
        function onArrived(n) {
            // focus mode doubles as Do Not Disturb: they wait in the panel
            // (critical ones still break through, unless the settings say otherwise)
            const held = ShellState.focus && Settings.focusHoldsNotifications
                && !(Settings.criticalBreaksFocus && n.urgency === NotificationUrgency.Critical);
            if (held || win.expanded || win.output !== ShellState.focusedOutput())
                return;
            if (!win.toast) {
                win.showToast(n);
            } else if (win.sameApp(win.toast, n)) {
                const more = win.toastMore + 1;
                win.showToast(n);
                win.toastMore = more;
            } else {
                win.toastQueue = win.toastQueue.filter(q => !win.sameApp(q, n)).concat([n]).slice(-3);
            }
        }
        // the notification on show was updated in place: its clock starts again
        function onUpdated(n) {
            if (win.toast === n)
                toastClock.restart();
        }
    }
    Connections {
        target: win.toast
        function onClosed() {
            win.toast = null;
        }
    }
    onExpandedChanged: if (expanded) {
        toastQueue = [];
        toast = null;
    }
    // a card takes over the notch: forget any peek, so closing it lands on compact
    onToastChanged: {
        if (toast) {
            enter.stop();
            peeking = false;
        } else {
            toastMore = 0;
            Qt.callLater(nextToast);
        }
    }
    // the next one waiting, if it's still around (not dismissed meanwhile)
    function nextToast() {
        if (toast || expanded)
            return;
        while (toastQueue.length > 0) {
            const n = toastQueue[0];
            toastQueue = toastQueue.slice(1);
            if (Notifs.list.some(x => x === n || x.id === n.id)) {
                showToast(n);
                return;
            }
        }
    }
    Timer {
        id: toastClock
        // its own time, plus reading time for a long text; 2.5 s while others wait
        interval: win.toastQueue.length > 0 ? 2500
            : Settings.toastSeconds * 1000 + Math.min(4000, ((win.toast?.body ?? "").length + (win.toast?.summary ?? "").length) * 25)
        running: win.toast !== null && !hover.hovered && win.toast.urgency !== NotificationUrgency.Critical
        onTriggered: win.toast = null
    }

    // ================= the island =================
    Surface {
        id: surface
        anchors.fill: parent
        color: Appearance.m3.surfaceContainerLowest

        bodyWidth: win.expandedView ? win.expandedView.implicitWidth + win.pad * 2
            : win.stage === "peek" ? peek.implicitWidth + win.pad * 2 + 8
            : compact.implicitWidth + win.pad * 2 + 4
        bodyHeight: win.expandedView ? win.expandedView.implicitHeight + win.pad * 2
            : win.stage === "peek" ? Appearance.island.peekH
            : Appearance.island.compactH
        topCorner: -Appearance.bar.flare
        bottomCorner: win.expandedView ? Appearance.island.dashRadius
            : win.stage === "peek" ? Appearance.island.peekRadius
            : Appearance.island.compactRadius
    }

    Item {
        id: body
        x: surface.body.x
        y: surface.body.y
        width: surface.body.width
        height: surface.body.height
        clip: true

        // Esc that a text field let through: stop typing and step back to the panel
        // underneath, if any (it doesn't close: one more Esc does)
        Keys.onEscapePressed: event => {
            keys.forceActiveFocus();
            if (ShellState.back(win.output))
                win.armStepBackClose();
            event.accepted = true;
        }

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered)
                    stepBackClose.stop();
                win.pointerChanged();
            }
        }

        // a click anywhere on the compact/peek island opens the dashboard
        TapHandler {
            enabled: !win.expanded && win.stage !== "toast"
            onTapped: ShellState.toggleDashboard(win.output)
        }

        Item {
            id: keys
            Keys.onEscapePressed: ShellState.stepBack(win.output) // back one panel, or close
        }

        Stage {
            active: win.stage === "compact"
            CompactView {
                id: compact
                anchors.centerIn: parent
                output: win.output
            }
        }

        Stage {
            active: win.stage === "peek"
            PeekView {
                id: peek
                anchors.centerIn: parent
                output: win.output
            }
        }

        Stage {
            active: win.stage === "dashboard"
            DashboardView {
                id: dash
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        // ---- requests that take over the notch ----
        Stage {
            active: win.stage === "approval"
            ApprovalView {
                id: approvalView
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
            }
        }

        Stage {
            active: win.stage === "consent"
            ConsentView {
                id: consentView
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
            }
        }

        Stage {
            active: win.stage === "auth"
            AuthView {
                id: authView
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
            }
        }

        // ---- panels, each opened from a dashboard tile or card ----
        Stage {
            active: win.stage === "agents"
            AgentsPanel {
                id: agentsPanel
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "sound"
            SoundPanel {
                id: soundPanel
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "bluetooth"
            BluetoothPanel {
                id: btPanel
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "power"
            PowerPanel {
                id: powerPanel
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "network"
            NetworkPanel {
                id: netPanel
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
                shown: win.stage === "network"
            }
        }

        Stage {
            active: win.stage === "clock"
            ClockPanel {
                id: clockPanel
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "toast"
            NotifToast {
                id: toastView
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                notification: win.toast
                more: win.toastMore
                onOpened: {
                    win.toast = null;
                    ShellState.open(win.output, "notifications");
                }
                onClosed: win.toast = null
            }
        }

        Stage {
            active: win.stage === "music"
            MusicView {
                id: musicView
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "notifications"
            NotificationsPanel {
                id: notifPanel
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "launcher"
            LauncherView {
                id: launcherView
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "session"
            SessionPanel {
                id: sessionPanel
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "remind"
            RemindPrompt {
                id: remindPrompt
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "reminders"
            RemindersPanel {
                id: remPanel
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }

        Stage {
            active: win.stage === "wallpaper"
            WallpaperView {
                id: wall
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                output: win.output
            }
        }
    }

    Timer {
        id: enter
        interval: Settings.peekDelay
        onTriggered: win.peeking = true
    }

    Timer {
        id: leave
        interval: Settings.closeDelay
        // the pointer leaving only ends the hover peek: an open panel stays until Esc or
        // a click outside it (ShellState.pinned, ClickCatcher)
        onTriggered: win.peeking = false
    }

    // Esc stepped back to the panel underneath: unless the pointer is on the island
    // (or comes onto it) within a second, the island closes
    function armStepBackClose() {
        stepBackClose.restart();
    }
    readonly property bool pointerOn: hover.hovered || (mediaOpen && mediaSat.hovered) || (agentOpen && agentSat.hovered)
    Timer {
        id: stepBackClose
        interval: 1000
        onTriggered: if (win.expanded && !win.pointerOn) ShellState.collapse()
    }
    Connections {
        target: ShellState
        function onSteppedBack(output) {
            if (output === win.output)
                win.armStepBackClose();
        }
        // anything opened or closed meanwhile cancels it
        // (back() changes the view before it signals, so its own change cancels nothing)
        function onExpandedChanged() {
            stepBackClose.stop();
        }
        function onViewChanged() {
            stepBackClose.stop();
        }
    }

    // A stage fades in a beat after the shape starts morphing, and out quickly.
    component Stage: Item {
        property bool active: false
        anchors.fill: parent
        opacity: active ? 1 : 0
        visible: opacity > 0
        scale: active ? 1 : 0.96
        Behavior on opacity {
            NumberAnimation {
                duration: active ? Motion.fade + 80 : Motion.fade / 2
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale { Anim {} }
    }
}
