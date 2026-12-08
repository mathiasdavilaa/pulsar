import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// App launcher: the notch turns into a search pill over a list of apps. Type to
// filter (services/Launcher.qml ranks them; an empty search shows the most used),
// ↑/↓ or Tab to move (one lit highlight glides between rows), Enter or a click
// to launch, Esc to close. The pointer selects the row it moves over, until a key
// is pressed: then only the keyboard moves the selection, until the pointer really
// moves again (rows scrolling under a still pointer don't count). Right-click an app for a small menu: launch, hide
// (Settings → Launcher lists hidden apps to bring back) and rename, which gives
// it an alias in the launcher.
Item {
    id: root

    property string output // the monitor it's on (a search sent from outside goes to the open one)

    readonly property int rowH: 44
    readonly property int rows: 8
    readonly property alias field: search
    // ---- commands (services/Commands.qml), behind "/": the list holds their rows ----
    // "/" lists the modules; Enter on one fills in "/volume " and the list becomes its
    // subcommands; Enter on one of those runs it (a dangerous one asks twice).
    readonly property bool commanding: search.text.startsWith("/")
    readonly property var module: commanding ? Commands.moduleOf(search.text) : null
    property var results: commanding ? Commands.rows(search.text) : Launcher.search(search.text)
    property string armed: "" // the dangerous row waiting for its second Enter (its id)
    function runRow(e) {
        if (e.fill !== undefined) {
            search.text = e.fill;
            search.cursorPosition = search.text.length;
            return;
        }
        if (e.danger && armed !== e.id) {
            armed = e.id;
            return;
        }
        armed = "";
        if (e.run() !== false && !e.stay)
            ShellState.collapse();
    }

    // ---- answers: what the search itself answers (the calculator, for now) ----
    // { code, title, detail, hint, run(), mono? } or null. While one is shown it starts
    // selected: Enter runs it; ↓ / Tab go into the apps, ↑ from the first comes back.
    readonly property var answer: {
        if (!commanding && Settings.launcherCalculator) {
            const r = Calculator.evaluate(search.text);
            if (r)
                return { code: 0xF00EC, title: r.text, detail: r.expr + " =", hint: "copies", mono: true, run: () => root.copy(Calculator.plain(r.value)) };
        }
        return null;
    }
    property bool answerSelected: true
    readonly property bool answerLit: answer !== null && answerSelected
    readonly property bool answerArmed: false
    readonly property int answerH: answer ? 56 + 10 : 0
    property bool copied: false
    function runAnswer() {
        if (answer)
            answer.run();
    }
    function copy(text) {
        Quickshell.execDetached(["wl-copy", "--", text]);
        copied = true;
        copiedClose.restart();
    }
    // "Copied" for a moment, then the launcher closes
    Timer {
        id: copiedClose
        interval: 550
        onTriggered: {
            root.copied = false;
            ShellState.collapse();
        }
    }

    // context menu: the app it's for (null = closed; the entry itself, not its row,
    // since renaming can reorder the list) and its mode
    property var menuEntry: null
    property string menuMode: "menu" // "menu" | "rename"
    readonly property bool menuOpen: menuEntry !== null

    implicitWidth: 520
    implicitHeight: bar.height + 10 + rows * rowH + 10 + keys.height

    // fresh every time it opens (with the search `pulsar call launcher <text>` left, if any)
    function reset() {
        closeMenu();
        armed = "";
        pointerActive = false; // a pointer resting where the launcher opens isn't a move
        lastPointer = Qt.point(-1, -1);
        search.text = ShellState.launcherQuery;
        ShellState.launcherQuery = "";
        list.currentIndex = 0;
        list.jumpTo(0);
        search.forceActiveFocus();
    }

    // a search sent while the launcher is already open
    Connections {
        target: ShellState
        function onLauncherQueryChanged() {
            if (ShellState.launcherQuery !== "" && ShellState.expanded === root.output && ShellState.view === "launcher") {
                root.closeMenu();
                search.text = ShellState.launcherQuery;
                ShellState.launcherQuery = "";
                search.forceActiveFocus();
            }
        }
    }

    // Hiding: the row first folds away (it fades and slides aside while its height
    // closes, and the rows below glide up into the gap), then the app is really
    // hidden. That changes the result count, and the list rebuilds itself at the
    // top: put it back where it was (no glide, no highlight slide), so nothing moves.
    property var leaving: null // the entry folding away
    property bool holding: false
    function hideEntry(e) {
        if (!e || leaving)
            return;
        closeMenu();
        leaving = e;
        leaveTimer.restart();
    }
    Timer {
        id: leaveTimer
        interval: Motion.reduceMotion ? 0 : 260
        onTriggered: root.finishHide()
    }
    function finishHide() {
        const e = leaving;
        const y = list.contentY, i = list.currentIndex;
        holding = true;
        Launcher.hide(e);
        leaving = null;
        list.jumpTo(y);
        list.currentIndex = Math.max(0, Math.min(list.count - 1, i));
        Qt.callLater(() => {
            list.jumpTo(y);
            holding = false;
        });
    }

    // ---- the pointer: it selects what it's over, but only while it's the one in use ----
    // A key press hands the selection to the keyboard; the pointer takes it back only
    // by really moving (its position on screen changes: rows sliding under a still
    // pointer, from the wheel or the arrows' scrolling, don't count).
    property bool pointerActive: false
    property point lastPointer: Qt.point(-1, -1)
    property bool hoverPick: false // a hover made this row current: don't scroll to it
    // a pointer move over something; true when it's a real move (and the pointer now leads)
    function pointerMoved(item, x, y) {
        const g = item.mapToGlobal(x, y);
        // (a few pixels of slack: a hand resting on the mouse isn't a move)
        if (Math.abs(g.x - lastPointer.x) < 3 && Math.abs(g.y - lastPointer.y) < 3)
            return pointerActive;
        const first = lastPointer.x < 0;
        lastPointer = g;
        if (!first) // (the launcher opening under a still pointer isn't a move)
            pointerActive = true;
        return pointerActive;
    }
    function hoverRow(i) {
        if (menuOpen || i === list.currentIndex && !answerLit)
            return;
        answerSelected = false;
        hoverPick = true;
        list.currentIndex = i;
        hoverPick = false;
    }

    function launch(i) {
        const e = results[i];
        if (e?.cmd)
            runRow(e); // a command row
        else
            launchEntry(e);
    }
    function launchEntry(e) {
        if (!e)
            return;
        Launcher.launch(e);
        ShellState.collapse();
    }

    function openMenu(i, px, py) {
        list.currentIndex = i;
        menuEntry = results[i] ?? null;
        menuMode = "menu";
        menu.x = Math.max(8, Math.min(width - menu.width - 8, px));
        menu.y = Math.max(bar.height + 6, Math.min(height - menu.height - 6, py));
    }
    function closeMenu() {
        menuEntry = null;
        menuMode = "menu";
        search.forceActiveFocus();
    }
    function startRename() {
        menuMode = "rename";
        rename.text = Launcher.displayName(menuEntry);
        rename.forceActiveFocus();
        rename.selectAll();
    }

    // ---- search ----
    Rectangle {
        id: bar
        width: parent.width
        height: 44
        radius: Appearance.round(height)
        color: Appearance.m3.surfaceContainerHigh

        Icon {
            id: lens
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            // the module's icon inside one, a prompt in the commands, else magnify
            code: root.module ? root.module.code : root.commanding ? 0xF018D : 0xF0349
            font.pixelSize: 16
            color: Appearance.m3.surfaceVariantFg
        }
        TextInput {
            id: search
            anchors.left: lens.right
            anchors.leftMargin: 12
            anchors.right: count.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            font.family: Appearance.font.family
            font.pixelSize: 15
            color: Appearance.m3.surfaceFg
            selectionColor: Appearance.m3.secondaryContainer
            selectedTextColor: Appearance.m3.surfaceFg
            onTextChanged: {
                root.menuEntry = null;
                root.answerSelected = true;
                root.armed = "";
                root.copied = false;
                list.currentIndex = 0;
                list.scrollTo(0);
            }

            Keys.onPressed: event => {
                root.pointerActive = false; // the keyboard leads now
                // with the menu open, Esc closes it and Enter launches its app
                if (root.menuOpen) {
                    if (event.key === Qt.Key_Escape)
                        root.closeMenu();
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        root.launchEntry(root.menuEntry);
                    else
                        return;
                    event.accepted = true;
                    return;
                }
                switch (event.key) {
                // → opens: the app, or (behind "/") the category on the row; only with the
                // cursor at the end of the text, so it still moves through what you typed
                case Qt.Key_Right: {
                    if (search.cursorPosition < search.text.length || root.answerLit)
                        return;
                    const e = root.results[list.currentIndex];
                    if (!e)
                        return;
                    if (root.commanding) {
                        if (e.fill === undefined)
                            return;
                        root.runRow(e);
                    } else {
                        root.launch(list.currentIndex);
                    }
                    break;
                }
                // ← steps back behind "/" (from a category to the list of them), and on an
                // app opens its menu; only with the cursor at the start (of the category's
                // argument, behind "/"), so it still moves through what you typed
                case Qt.Key_Left: {
                    if (root.commanding) {
                        if (!root.module || search.cursorPosition > search.text.indexOf(" ") + 1)
                            return;
                        search.text = "/";
                        break;
                    }
                    if (search.cursorPosition > 0 || root.answerLit)
                        return;
                    const e = root.results[list.currentIndex];
                    if (!e || e.cmd)
                        return;
                    root.openMenu(list.currentIndex, 64, list.y + (list.currentIndex + 1) * root.rowH - list.contentY - 6);
                    break;
                }
                case Qt.Key_Tab:
                    // on a module's row, Tab opens it like Enter
                    if (root.commanding && root.results[list.currentIndex]?.fill !== undefined) {
                        root.launch(list.currentIndex);
                        break;
                    }
                    // fall through: down
                // the list wraps round: down from the last goes to the first (the answer,
                // when there is one), up from the first to the last
                case Qt.Key_Down:
                    if (root.answerLit) {
                        root.answerSelected = false; // down into the apps
                        list.currentIndex = 0;
                    } else if (list.currentIndex >= list.count - 1) {
                        if (root.answer)
                            root.answerSelected = true;
                        list.currentIndex = 0;
                    } else {
                        list.currentIndex = list.currentIndex + 1;
                    }
                    break;
                case Qt.Key_Up:
                case Qt.Key_Backtab:
                    if (root.answer && !root.answerLit && list.currentIndex === 0) {
                        root.answerSelected = true; // back up to the answer
                    } else if (root.answerLit || list.currentIndex <= 0) {
                        root.answerSelected = false;
                        list.currentIndex = list.count - 1;
                    } else {
                        list.currentIndex = list.currentIndex - 1;
                    }
                    break;
                case Qt.Key_PageDown:
                    list.currentIndex = Math.min(list.count - 1, list.currentIndex + root.rows);
                    break;
                case Qt.Key_PageUp:
                    list.currentIndex = Math.max(0, list.currentIndex - root.rows);
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    if (root.answerLit)
                        root.runAnswer();
                    else
                        root.launch(list.currentIndex);
                    break;
                case Qt.Key_Escape:
                    // a step back at a time: a module → the modules → the apps → closed
                    if (root.module)
                        search.text = "/";
                    else if (root.commanding)
                        search.text = "";
                    else
                        ShellState.collapse();
                    break;
                default:
                    return;
                }
                event.accepted = true;
            }

            StyledText {
                visible: search.text === ""
                anchors.verticalCenter: parent.verticalCenter
                text: "Search apps, or / for commands"
                color: Appearance.m3.outline
                font.pixelSize: 15
            }
            // inside a module with nothing typed yet: what it takes, after the cursor
            StyledText {
                visible: root.module !== null && /^\/\S+\s+$/.test(search.text)
                x: search.contentWidth + 2
                anchors.verticalCenter: parent.verticalCenter
                text: root.module?.placeholder ?? ""
                color: Appearance.m3.outline
                font.pixelSize: 15
            }
            // the modules list with nothing after "/": say so
            StyledText {
                visible: search.text === "/"
                x: search.contentWidth + 4
                anchors.verticalCenter: parent.verticalCenter
                text: "a module, or pick one below"
                color: Appearance.m3.outline
                font.pixelSize: 15
            }
        }
        Caps {
            id: count
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            text: root.results.length + (root.commanding ? (root.results.length === 1 ? " command" : " commands")
                : root.results.length === 1 ? " app" : " apps")
            color: Appearance.m3.outline
        }
    }

    // ---- the answer card (above the apps; they make room for it) ----
    MouseArea {
        id: answerCard
        // lit in the accent; a dangerous command waiting for its second Enter in the error colour
        readonly property color bg: root.answerArmed ? Appearance.m3.error : Appearance.m3.primary
        readonly property color fg: root.answerArmed ? Appearance.m3.errorFg : Appearance.m3.primaryFg
        y: bar.height + 10
        width: parent.width
        height: 56
        visible: root.answer !== null
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.runAnswer()
        onPositionChanged: mouse => {
            if (root.pointerMoved(answerCard, mouse.x, mouse.y) && !root.menuOpen)
                root.answerSelected = true;
        }

        Rectangle {
            anchors.fill: parent
            radius: Appearance.round(height)
            color: root.answerLit ? answerCard.bg : answerCard.containsMouse ? Appearance.m3.surfaceContainerHigh : Appearance.m3.surfaceContainer
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
        // the icon in a circle concentric with the card's round end
        Rectangle {
            id: answerBadge
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: 40
            radius: Appearance.corner(20)
            color: root.answerLit ? Qt.alpha(answerCard.fg, 0.12) : Appearance.m3.surfaceContainerHighest
            Icon {
                anchors.centerIn: parent
                code: root.copied ? 0xF012C : (root.answer?.code ?? 0) // check once copied
                font.pixelSize: 18
                color: root.answerLit ? answerCard.fg : Appearance.m3.surfaceFg
            }
        }
        Column {
            anchors.left: answerBadge.right
            anchors.leftMargin: 12
            anchors.right: answerKey.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            StyledText {
                width: parent.width
                elide: Text.ElideLeft
                text: root.answer?.detail ?? ""
                font.family: root.answer?.mono ? Appearance.font.mono : Appearance.font.family
                font.pixelSize: Appearance.font.small
                color: root.answerLit ? answerCard.fg : Appearance.m3.outline
                opacity: root.answerLit ? 0.7 : 1
            }
            StyledText {
                width: parent.width
                elide: Text.ElideRight
                text: root.answer?.title ?? ""
                font.family: root.answer?.mono ? Appearance.font.mono : Appearance.font.family
                font.pixelSize: 19
                font.weight: Font.DemiBold
                color: root.answerLit ? answerCard.fg : Appearance.m3.surfaceFg
            }
        }
        // what Enter does here
        Row {
            id: answerKey
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            visible: root.answerLit || root.copied
            Keycap {
                visible: !root.copied
                anchors.verticalCenter: parent.verticalCenter
                text: "Enter"
                size: 18
                inverted: true
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.copied ? "Copied" : root.answerArmed ? "again to confirm" : (root.answer?.hint ?? "")
                font.pixelSize: Appearance.font.small
                color: answerCard.fg
            }
        }
    }

    // ---- results ----
    ListView {
        id: list
        y: bar.height + 10 + root.answerH
        width: parent.width
        height: root.rows * root.rowH - root.answerH
        clip: true
        model: root.results.length
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        // every row exists up front (a few dozen apps), so none is built, nor its icon
        // decoded, in the middle of a scroll
        cacheBuffer: 4000
        // scrolling is ours (below), so it glides like the highlight instead of jumping
        interactive: false

        // ---- smooth scrolling: contentY follows a target (`aimY`) a fraction of the way
        // each frame (exponential smoothing). A new key press or wheel notch only moves
        // the target, so the motion never restarts or jumps in speed. The highlight
        // follows its row the same way, at the same rate, so the two move together.
        // The steps are taken on this window's own frames (`afterAnimating`), not on
        // Qt's animation clock: with one window per monitor (144 + 60 Hz here) that
        // clock ticks every 6 ms, out of step with the screen, and every few frames
        // one moved twice as far (the stutter). One step per drawn frame can't. ----
        readonly property real glideRate: 16 // per second: ~95 % of the way in 190 ms
        readonly property real maxY: Math.max(0, contentHeight - height)
        property real aimY: 0
        // The wheel glides on a critically damped spring instead (`springy`): it keeps
        // its velocity, so notch after notch the list speeds up and eases out in one
        // motion. With the plain smoothing each notch restarted at full speed and
        // slowed to almost nothing before the next (little hops).
        property bool springy: false
        property real vel: 0 // px/s, the spring's
        readonly property real springW: 12 // rad/s: settles ~0.35 s after the last notch; the speed ripples ~7 % between notches (18 rippled ~18 %, the plain smoothing ~45 %)
        function scrollTo(y, wheel) {
            springy = wheel === true;
            if (!springy)
                vel = 0;
            aimY = Math.max(0, Math.min(maxY, y));
            if (Motion.reduceMotion) {
                contentY = aimY;
                vel = 0;
            }
            kick();
        }
        // straight there, no glide (opening, restoring after a hide, touchpads)
        function jumpTo(y) {
            springy = false;
            vel = 0;
            aimY = Math.max(0, Math.min(maxY, y));
            contentY = aimY;
        }
        onMaxYChanged: if (aimY > maxY) jumpTo(maxY)

        // the frame loop: runs while the list or the highlight is still on its way
        readonly property bool gliding: Math.abs(contentY - aimY) > 0.25 || Math.abs(vel) > 2
            || (highlightItem !== null && Math.abs(highlightItem.shownY - highlightItem.targetY) > 0.25)
        property real lastFrame: 0
        property real frameDt: 1 / 144 // seconds, smoothed (Date.now is only ms-precise)
        function kick() {
            if (Window.window)
                Window.window.update();
        }
        function glideStep() {
            const now = Date.now();
            if (lastFrame > 0) {
                const dt = Math.min(0.05, Math.max(0.002, (now - lastFrame) / 1000));
                // a dropped frame counts in full; otherwise the steady average
                frameDt = dt > frameDt * 1.6 ? dt : frameDt * 0.85 + dt * 0.15;
            }
            lastFrame = now;
            const k = 1 - Math.exp(-(lastFrame > 0 ? frameDt : 1 / 144) * glideRate);
            const d = aimY - contentY;
            if (springy) {
                // semi-implicit Euler on x'' = w²(aim − x) − 2w·x' (critical damping)
                const dt = frameDt;
                vel += (springW * springW * d - 2 * springW * vel) * dt;
                const free = contentY + vel * dt;
                const y = Math.max(0, Math.min(maxY, free));
                if (y !== free)
                    vel = 0; // (it hit an end)
                if (Math.abs(aimY - y) < 0.5 && Math.abs(vel) < 2) {
                    contentY = aimY;
                    vel = 0;
                    springy = false;
                } else {
                    contentY = y;
                }
            } else if (Math.abs(d) > 0.25) {
                contentY = Math.abs(d) < 0.5 ? aimY : contentY + d * k;
            }
            const h = highlightItem;
            if (h) {
                const e = h.targetY - h.shownY;
                if (Math.abs(e) > 0.25)
                    h.shownY = Math.abs(e) < 0.5 ? h.targetY : h.shownY + e * k;
            }
            if (gliding)
                kick();
            else
                lastFrame = 0;
        }
        Connections {
            target: list.Window.window
            enabled: list.gliding
            function onAfterAnimating() {
                list.glideStep();
            }
        }
        onGlidingChanged: if (gliding) kick()
        // keep the selected row in view while arrowing through
        onCurrentIndexChanged: {
            if (root.holding || root.hoverPick)
                return;
            const top = currentIndex * root.rowH;
            if (top < aimY)
                scrollTo(top);
            else if (top + root.rowH > aimY + height)
                scrollTo(top + root.rowH - height);
        }
        // the pointer in use selects the row it's over. Measured on the list itself,
        // which stays put while its content scrolls: rows gliding under a still
        // pointer send hover events from a frame behind, which measured on a row
        // looked like a move and yanked the keyboard's selection to the pointer.
        HoverHandler {
            id: listHover
            onPointChanged: {
                // (in window coordinates, so whatever the handler is attached to, scrolling
                // never shows up as a move)
                const p = list.mapFromItem(null, point.scenePosition.x, point.scenePosition.y);
                if (!root.pointerMoved(list, p.x, p.y))
                    return;
                const i = list.indexAt(p.x, p.y + list.contentY);
                const e = root.results[i] ?? null;
                if (i >= 0 && !(root.leaving && e && e.id === root.leaving.id))
                    root.hoverRow(i);
            }
        }
        // the mouse wheel: a notch is a row and a half (two notches, three rows),
        // gliding on the spring (the user's wish: weighty, but one fluid motion across
        // notches). Its steps add up (a high-resolution wheel sends fractions of a
        // notch) and land on row boundaries.
        property real wheelAcc: 0
        readonly property real notchPerRow: 80 // wheel units per row (a notch is 120): 1.5 rows a notch
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse
            onWheel: event => {
                // (some wheels only report pixels: 120 units or ~one row of them is a notch)
                list.wheelAcc += event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y * 120 / root.rowH;
                const steps = Math.trunc(list.wheelAcc / list.notchPerRow);
                if (steps === 0)
                    return;
                list.wheelAcc -= steps * list.notchPerRow;
                list.scrollTo((Math.round(list.aimY / root.rowH) - steps) * root.rowH, true);
            }
        }
        // a touchpad's pixel deltas are already smooth: they move it directly
        WheelHandler {
            acceptedDevices: PointerDevice.TouchPad
            onWheel: event => list.jumpTo(list.contentY - (event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 120 * root.rowH))
        }

        // one lit pill that glides to the selected row
        highlightFollowsCurrentItem: false
        highlight: Rectangle {
            id: hl
            width: list.width
            height: Math.max(0, (list.currentItem?.height ?? root.rowH) - 4)
            visible: list.count > 0 && !root.answerLit
            radius: Appearance.round(height)
            // the accent; a dangerous command waiting for its second Enter in the error colour
            color: root.armed !== "" && root.results[list.currentIndex]?.id === root.armed ? Appearance.m3.error : Appearance.m3.primary
            // follows its row like the scroll does (see glideRate)
            readonly property real targetY: (list.currentItem?.y ?? 0) + 2
            // (not bound to targetY: the frame animation moves it there)
            property real shownY: 0
            Component.onCompleted: shownY = targetY
            y: shownY
            onTargetYChanged: if (root.holding || Motion.reduceMotion) shownY = targetY
        }

        delegate: MouseArea {
            id: row
            required property int index
            readonly property var entry: root.results[index] ?? null
            readonly property bool folding: root.leaving !== null && entry !== null && entry.id === root.leaving.id
            readonly property bool current: ListView.isCurrentItem && !root.answerLit
            readonly property bool isCmd: entry?.cmd === true // a command row ("/"), not an app
            readonly property bool armedRow: isCmd && root.armed !== "" && root.armed === entry.id
            readonly property color fg: armedRow ? Appearance.m3.errorFg : Appearance.m3.primaryFg

            width: list.width
            height: folding ? 0 : root.rowH
            clip: true
            Behavior on height { NumberAnimation { duration: Motion.reduceMotion ? 0 : 260; easing.type: Easing.InOutCubic } }
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            // the pointer in use selects the row it's over
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    if (row.isCmd)
                        return; // (the menu is for apps)
                    const p = row.mapToItem(root, mouse.x, mouse.y);
                    root.openMenu(index, p.x, p.y + 6);
                } else if (!root.menuOpen) {
                    root.launch(index);
                }
            }

            // the row's content, which slides aside and fades as it folds away
            Item {
                id: rowBody
                width: row.width
                height: root.rowH
                anchors.verticalCenter: parent.verticalCenter
                opacity: row.folding ? 0 : 1
                transform: Translate { x: row.folding ? -24 : 0; Behavior on x { NumberAnimation { duration: Motion.reduceMotion ? 0 : 220; easing.type: Easing.InCubic } } }
                Behavior on opacity { NumberAnimation { duration: Motion.reduceMotion ? 0 : 180 } }

                IconImage {
                    id: appIcon
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 26
                    asynchronous: true
                    visible: !row.isCmd
                    source: row.isCmd ? "" : row.entry ? (Apps.iconSource(row.entry.icon) || Quickshell.iconPath("application-x-executable", true)) : ""
                }
                // a command's glyph; for an app with no icon anywhere (not even the
                // theme's generic one), an app glyph
                Icon {
                    anchors.centerIn: appIcon
                    visible: row.isCmd || String(appIcon.source) === "" || appIcon.status === Image.Error
                    code: row.isCmd ? (row.entry.code ?? 0xF018D) : 0xF003B // apps
                    font.pixelSize: 18
                    color: row.current ? row.fg : row.isCmd ? Appearance.m3.surfaceVariantFg : Appearance.m3.outline
                }
                StyledText {
                    anchors.left: appIcon.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: row.isCmd ? 16 + Math.min(cmdNote.implicitWidth, 200) + 12 : sourceBadge.visible ? 16 + 14 + 12 : 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: !row.entry ? "" : row.isCmd ? (row.armedRow ? "Press Enter again: " + row.entry.title : row.entry.title) : Launcher.displayName(row.entry)
                    elide: Text.ElideRight
                    font.weight: Font.Medium
                    color: row.current ? row.fg : row.armedRow ? Appearance.m3.error : Appearance.m3.surfaceFg
                }
                // a command's note at the far end (and a chevron on a module: Enter opens it)
                Row {
                    visible: row.isCmd
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    StyledText {
                        id: cmdNote
                        width: Math.min(implicitWidth, 200)
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.armedRow ? "to confirm" : (row.entry?.subtitle ?? "")
                        font.pixelSize: Appearance.font.small
                        color: row.current ? row.fg : Appearance.m3.outline
                        opacity: row.current ? 0.75 : 1
                    }
                    Icon {
                        visible: row.entry?.fill !== undefined
                        anchors.verticalCenter: parent.verticalCenter
                        code: 0xF0142 // chevron-right
                        font.pixelSize: 14
                        color: row.current ? row.fg : Appearance.m3.outline
                    }
                }
                // where it comes from: Nix, Flatpak, Steam, the distro's packages…
                SourceBadge {
                    id: sourceBadge
                    info: Settings.launcherSources && !row.isCmd ? Launcher.badgeOf(row.entry) : null
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    size: 14
                    color: row.current ? Appearance.m3.primaryFg : Appearance.m3.outline
                    opacity: row.current ? 0.8 : 1
                }
            }
        }

        StyledText {
            anchors.centerIn: parent
            visible: list.count === 0 && root.answer === null
            text: !root.commanding ? "No apps match “" + search.text + "”"
                : root.module ? (root.module.placeholder || "Nothing here") : "No module matches"
            color: Appearance.m3.outline
        }
    }

    // ---- how to get around: keycaps for the keys, a mouse for the right click ----
    Row {
        id: keys
        anchors.horizontalCenter: parent.horizontalCenter
        y: list.y + list.height + 10
        height: 20
        spacing: 14
        Hint { caps: ["↑", "↓"]; label: "Move" }
        Hint { caps: ["Tab"]; label: "Next" }
        Hint {
            caps: ["Enter"]
            label: root.answerLit ? "Copy"
                : root.commanding ? (root.results[list.currentIndex]?.fill !== undefined ? "Open" : "Run")
                : "Open"
        }
        Hint { caps: ["Esc"]; label: root.commanding ? "Back" : "Close" }
        Row {
            visible: !root.commanding // (the menu is for apps)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF037D // mouse
                font.pixelSize: 13
                color: Appearance.m3.surfaceVariantFg
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Right-click for options"
                font.pixelSize: Appearance.font.small
                color: Appearance.m3.outline
            }
        }
    }

    // ---- context menu ----
    // anywhere else closes it
    MouseArea {
        anchors.fill: parent
        visible: root.menuOpen
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.closeMenu()
    }
    Rectangle {
        id: menu
        readonly property bool open: root.menuOpen
        width: 196
        height: menuCol.implicitHeight + 12
        radius: Appearance.corner(18)
        color: Appearance.m3.surfaceContainer
        border.width: 1
        border.color: Appearance.m3.outlineVariant
        opacity: open ? 1 : 0
        scale: open ? 1 : 0.94
        transformOrigin: Item.TopLeft
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Column {
            id: menuCol
            x: 6
            y: 6
            width: parent.width - 12

            // the app it's about
            StyledText {
                width: parent.width
                leftPadding: 10
                rightPadding: 10
                topPadding: 4
                bottomPadding: 6
                text: root.menuEntry ? Launcher.displayName(root.menuEntry) : ""
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.small
                font.weight: Font.DemiBold
                color: Appearance.m3.surfaceVariantFg
            }

            // ---- options ----
            Column {
                width: parent.width
                visible: root.menuMode === "menu"
                MenuItem {
                    code: 0xF040A // play
                    label: "Launch"
                    onClicked: root.launchEntry(root.menuEntry)
                }
                MenuItem {
                    code: 0xF0209 // eye-off
                    label: "Hide"
                    onClicked: root.hideEntry(root.menuEntry)
                }
                MenuItem {
                    code: 0xF03EB // pencil
                    label: "Rename"
                    hint: root.menuEntry && Launcher.aliases[root.menuEntry.id] ? "alias" : ""
                    onClicked: root.startRename()
                }
            }

            // ---- rename: an alias for the launcher ----
            Column {
                width: parent.width
                visible: root.menuMode === "rename"
                spacing: 6
                Rectangle {
                    width: parent.width
                    height: 34
                    radius: Appearance.round(height)
                    color: Appearance.m3.surfaceContainerHighest
                    TextInput {
                        id: rename
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        maximumLength: 40
                        font.family: Appearance.font.family
                        font.pixelSize: Appearance.font.size
                        color: Appearance.m3.surfaceFg
                        selectionColor: Appearance.m3.secondaryContainer
                        selectedTextColor: Appearance.m3.surfaceFg
                        onAccepted: {
                            const e = root.menuEntry;
                            Launcher.setAlias(e, text);
                            root.closeMenu();
                            // the new name may move it: keep it selected
                            list.currentIndex = Math.max(0, root.results.indexOf(e));
                        }
                        Keys.onEscapePressed: event => {
                            root.closeMenu();
                            event.accepted = true;
                        }
                    }
                }
                // how to finish: a keycap, then the rule for an empty name
                Row {
                    leftPadding: 10
                    bottomPadding: 6
                    spacing: 6
                    Keycap {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Enter"
                        size: 16
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "saves · empty resets"
                        font.pixelSize: 10
                        color: Appearance.m3.outline
                    }
                }
            }
        }
    }

    // one shortcut: its keycaps side by side, then what it does
    component Hint: Row {
        property var caps: []
        property string label
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4
        Repeater {
            model: parent.caps
            delegate: Keycap {
                required property string modelData
                text: modelData
                size: 20
            }
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 3
            text: parent.label
            font.pixelSize: Appearance.font.small
            color: Appearance.m3.outline
        }
    }

    component MenuItem: MouseArea {
        id: mi
        property int code
        property string label
        property string hint
        width: parent.width
        height: 34
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        opacity: enabled ? 1 : 0.45

        Rectangle {
            anchors.fill: parent
            radius: Appearance.round(height)
            color: mi.containsMouse && mi.enabled ? Appearance.m3.surfaceContainerHighest : "transparent"
            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }
        Icon {
            id: miIcon
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            code: mi.code
            font.pixelSize: 13
        }
        StyledText {
            anchors.left: miIcon.right
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: mi.label
        }
        Caps {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: mi.hint !== ""
            text: mi.hint
            font.pixelSize: 9
            color: Appearance.m3.outline
        }
    }
}
