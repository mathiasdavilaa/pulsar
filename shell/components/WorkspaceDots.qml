import QtQuick
import qs.config
import qs.services

// Horizontal workspace dots; the active one is a primary cookie that slides and
// rolls toward the workspace it moves to (Zenith). Click focuses, scroll navigates,
// right-click sends one to the next monitor.
// At most `maxVisible` show (so many workspaces never run into the clock): the row
// scrolls to keep the active one in view, with a dot of margin, as you move along,
// and a dot at an edge with more hidden beyond it shrinks to say so.
Item {
    id: root

    required property string output
    property int slot: 16
    property int cookieSize: 18
    property int maxVisible: 5

    property var list: Niri.workspacesOn(output) // (settable, for tests)
    readonly property int activeIndex: Math.max(0, list.findIndex(w => w.is_active))
    readonly property int shown: Math.min(list.length, maxVisible)

    // the first workspace in view; moves only when the active one would leave it
    property int first: 0
    function follow() {
        const n = list.length, k = maxVisible;
        if (n <= k) {
            first = 0;
            return;
        }
        let f = Math.max(0, Math.min(first, n - k));
        if (activeIndex <= f && f > 0)
            f = Math.max(0, activeIndex - 1);
        else if (activeIndex >= f + k - 1 && f + k < n)
            f = Math.min(n - k, activeIndex - k + 2);
        first = f;
    }
    onActiveIndexChanged: follow()
    onListChanged: follow()
    Component.onCompleted: follow()

    implicitWidth: shown * slot
    implicitHeight: cookieSize + 4

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => Niri.focusWorkspaceRelative(root.output, wheel.angleDelta.y > 0 ? -1 : 1)
    }

    // the window onto the row, a little wider than the slots: the cookie is larger
    // than a slot in the notch (16 on 14 px), and on the first workspace the clip cut
    // its left edge (the scallops turning made it flicker); the dots beyond an edge
    // sit further in than this margin, so they stay hidden
    readonly property int bleed: Math.ceil(Math.max(0, cookieSize - slot) / 2) + 2
    Item {
        id: track
        x: -root.bleed
        width: root.shown * root.slot + root.bleed * 2
        height: parent.height
        clip: true

        // the whole row, slid so `first` is at the left edge
        Item {
            id: strip
            x: root.bleed - root.first * root.slot
            width: root.list.length * root.slot
            height: parent.height
            Behavior on x { Anim {} }

            Cookie {
                id: cookie
                width: root.cookieSize
                height: root.cookieSize
                anchors.verticalCenter: parent.verticalCenter
                x: root.activeIndex * root.slot + (root.slot - width) / 2
                color: (root.list[root.activeIndex]?.is_urgent ?? false) ? Appearance.m3.error : Appearance.m3.primary
                Behavior on x { Anim {} }

                // rolls toward where it goes: clockwise to the right, counter-
                // clockwise to the left, one step per slot crossed
                property int turns: 0
                property int lastIndex: 0  // set once, not bound: a binding could update before the handler runs
                Component.onCompleted: lastIndex = root.activeIndex
                rotation: turns * 45
                Behavior on rotation { NumberAnimation { duration: Motion.move; easing.type: Easing.OutCubic } }
                Connections {
                    target: root
                    function onActiveIndexChanged() {
                        cookie.turns += root.activeIndex - cookie.lastIndex;
                        cookie.lastIndex = root.activeIndex;
                    }
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter

                // model = count (not the array), so delegates survive workspace switches
                Repeater {
                    model: root.list.length

                    delegate: MouseArea {
                        id: dot
                        required property int index
                        readonly property var ws: root.list[index] ?? null
                        readonly property bool active: index === root.activeIndex
                        readonly property bool occupied: (ws?.active_window_id ?? null) !== null
                        // at an edge of the view with more hidden beyond it
                        readonly property bool edge: (index === root.first && root.first > 0)
                            || (index === root.first + root.shown - 1 && root.first + root.shown < root.list.length)

                        width: root.slot
                        height: root.implicitHeight
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // right-click sends the workspace to the next monitor (a trial)
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            mouse.accepted = true;
                            if (!ws)
                                return;
                            if (mouse.button === Qt.RightButton)
                                Niri.moveWorkspaceToNextMonitor(ws.id, root.output);
                            else
                                Niri.focusWorkspace(ws.id);
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: dot.containsMouse && !dot.active ? 8 : dot.edge ? 3 : 5
                            height: width
                            radius: Appearance.round(width)
                            opacity: dot.active ? 0 : 1
                            color: (dot.ws?.is_urgent ?? false) ? Appearance.m3.error
                                : dot.occupied || dot.containsMouse ? Appearance.m3.surfaceVariantFg
                                : Appearance.m3.outlineVariant
                            Behavior on width { Anim {} }
                            Behavior on opacity { NumberAnimation { duration: Motion.fade } }
                            Behavior on color { ColorAnimation { duration: Motion.fade } }
                        }
                    }
                }
            }
        }
    }
}
