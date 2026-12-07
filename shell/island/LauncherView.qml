import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// App launcher: the notch turns into a search pill over a list of apps. Type to
// filter (services/Launcher.qml ranks them; an empty search shows the most used),
// ↑/↓ or Tab to move (one lit highlight glides between rows), Enter or a click
// to launch, Esc to close. The pointer only clicks: hovering never moves the
// selection. Right-click an app for a small menu: launch, hide
// (Settings → Launcher lists hidden apps to bring back) and rename, which gives
// it an alias in the launcher.
Item {
    id: root

    property string output // the monitor it's on (a search sent from outside goes to the open one)

    readonly property int rowH: 44
    readonly property int rows: 8
    readonly property alias field: search
    property var results: Launcher.search(search.text)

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

    function launch(i) {
        launchEntry(results[i]);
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
        radius: height / 2
        color: Appearance.m3.surfaceContainerHigh

        Icon {
            id: lens
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            code: 0xF0349 // magnify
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
                list.currentIndex = 0;
                list.scrollTo(0);
            }

            Keys.onPressed: event => {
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
                case Qt.Key_Down:
                case Qt.Key_Tab:
                    list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1);
                    break;
                case Qt.Key_Up:
                case Qt.Key_Backtab:
                    list.currentIndex = Math.max(0, list.currentIndex - 1);
                    break;
                case Qt.Key_PageDown:
                    list.currentIndex = Math.min(list.count - 1, list.currentIndex + root.rows);
                    break;
                case Qt.Key_PageUp:
                    list.currentIndex = Math.max(0, list.currentIndex - root.rows);
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    root.launch(list.currentIndex);
                    break;
                case Qt.Key_Escape:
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
                text: "Search apps…"
                color: Appearance.m3.outline
                font.pixelSize: 15
            }
        }
        Caps {
            id: count
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            text: root.results.length + (root.results.length === 1 ? " app" : " apps")
            color: Appearance.m3.outline
        }
    }

    // ---- results ----
    ListView {
        id: list
        y: bar.height + 10
        width: parent.width
        height: root.rows * root.rowH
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
        function scrollTo(y) {
            aimY = Math.max(0, Math.min(maxY, y));
            if (Motion.reduceMotion)
                contentY = aimY;
            kick();
        }
        // straight there, no glide (opening, restoring after a hide, touchpads)
        function jumpTo(y) {
            aimY = Math.max(0, Math.min(maxY, y));
            contentY = aimY;
        }
        onMaxYChanged: if (aimY > maxY) jumpTo(maxY)

        // the frame loop: runs while the list or the highlight is still on its way
        readonly property bool gliding: Math.abs(contentY - aimY) > 0.25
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
            if (Math.abs(d) > 0.25)
                contentY = Math.abs(d) < 0.5 ? aimY : contentY + d * k;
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
            if (root.holding)
                return;
            const top = currentIndex * root.rowH;
            if (top < aimY)
                scrollTo(top);
            else if (top + root.rowH > aimY + height)
                scrollTo(top + root.rowH - height);
        }
        // the wheel: a notch is a row and a half, eased; a touchpad's pixel deltas
        // are already smooth, so they move it directly
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (event.pixelDelta.y !== 0) {
                    list.jumpTo(list.contentY - event.pixelDelta.y);
                } else {
                    list.scrollTo(list.aimY - event.angleDelta.y / 120 * root.rowH * 1.5);
                }
            }
        }

        // one lit pill that glides to the selected row
        highlightFollowsCurrentItem: false
        highlight: Rectangle {
            id: hl
            width: list.width
            height: Math.max(0, (list.currentItem?.height ?? root.rowH) - 4)
            visible: list.count > 0
            radius: height / 2
            color: Appearance.m3.primary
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
            readonly property bool current: ListView.isCurrentItem

            width: list.width
            height: folding ? 0 : root.rowH
            clip: true
            Behavior on height { NumberAnimation { duration: Motion.reduceMotion ? 0 : 260; easing.type: Easing.InOutCubic } }
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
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
                    source: row.entry ? (Apps.iconSource(row.entry.icon) || Quickshell.iconPath("application-x-executable", true)) : ""
                }
                // no icon anywhere (not even the theme's generic one): an app glyph
                Icon {
                    anchors.centerIn: appIcon
                    visible: String(appIcon.source) === "" || appIcon.status === Image.Error
                    code: 0xF003B // apps
                    font.pixelSize: 18
                    color: row.current ? Appearance.m3.primaryFg : Appearance.m3.outline
                }
                StyledText {
                    anchors.left: appIcon.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: sourceBadge.visible ? 16 + 14 + 12 : 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.entry ? Launcher.displayName(row.entry) : ""
                    elide: Text.ElideRight
                    font.weight: Font.Medium
                    color: row.current ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
                }
                // where it comes from: Nix, Flatpak, Steam, the distro's packages…
                SourceBadge {
                    id: sourceBadge
                    info: Settings.launcherSources ? Launcher.badgeOf(row.entry) : null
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
            visible: list.count === 0
            text: "No apps match “" + search.text + "”"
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
        Hint { caps: ["Enter"]; label: "Open" }
        Hint { caps: ["Esc"]; label: "Close" }
        Row {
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
        radius: 18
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
                    radius: height / 2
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
            radius: height / 2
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
