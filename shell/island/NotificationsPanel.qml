import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Notifications panel: everything still around, grouped by app (the app with the
// newest first), each group a pile like a phone's: the newest on top, the next ones
// tucked behind it; a click on the pile fans it out ("Show less" stacks it again),
// with × for the whole group; each card has its actions and ×; Clear all in the
// header. Opening it marks them seen. (Focus mode, toggled from the dashboard, keeps
// them from popping up.)
Item {
    id: root

    required property string output

    readonly property real listH: Math.max(96, Math.min(380, listCol.implicitHeight))
    property real now: Date.now()
    // the groups opened by a click on their pile (by app key); closed again when the panel closes
    property var openGroups: ({})
    function toggleGroup(key) {
        const o = Object.assign({}, openGroups);
        o[key] = !o[key];
        openGroups = o;
    }

    implicitWidth: 470
    implicitHeight: header.height + 14 + 1 + 14 + listH

    onVisibleChanged: if (visible) {
        Notifs.markSeen();
        now = Date.now();
    } else {
        openGroups = {};
    }
    // keep the "5m" ages fresh while it shows
    Timer {
        interval: 30000
        repeat: true
        running: root.visible
        onTriggered: root.now = Date.now()
    }

    PanelHeader {
        id: header
        width: parent.width
        back: true
        output: root.output
        code: ShellState.focus ? 0xF009B : 0xF009A // bell-off / bell
        title: "Notifications"
        subtitle: Notifs.count === 0 ? "All caught up" : Notifs.count + (Notifs.count > 1 ? " waiting" : " waiting")

        Row {
            spacing: 8
            MouseArea {
                id: clear
                visible: Notifs.count > 0
                width: clearText.implicitWidth + 24
                height: 32
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifs.clearAll()
                Rectangle {
                    anchors.fill: parent
                    radius: Appearance.round(height)
                    color: clear.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                    Behavior on color { ColorAnimation { duration: Motion.hover } }
                }
                StyledText {
                    id: clearText
                    anchors.centerIn: parent
                    text: "Clear all"
                    font.pixelSize: Appearance.font.small
                    font.weight: Font.Medium
                }
            }
        }
    }

    Rule {
        id: rule
        y: header.height + 14
        width: parent.width
    }

    Flickable {
        y: rule.y + 15
        width: parent.width
        height: root.listH
        contentHeight: listCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: listCol
            width: parent.width
            spacing: 14

            // one group per app: its name and count over its newest card; the rest
            // tucked behind it until a click on the pile opens them
            Repeater {
                model: Notifs.groups
                delegate: Column {
                    id: group
                    required property var modelData
                    readonly property int more: modelData.items.length - 1
                    readonly property bool open: root.openGroups[modelData.key] === true && more > 0
                    width: listCol.width
                    spacing: 6

                    // the app, how many, and the group's own controls
                    Item {
                        width: parent.width
                        height: 24
                        Caps {
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - controls.width - 18
                            elide: Text.ElideRight
                            text: group.modelData.appName + (group.more > 0 ? "  ·  " + (group.more + 1) : "")
                        }
                        Row {
                            id: controls
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            TextPill {
                                visible: group.open // (a click on the pile opens it)
                                height: 24
                                text: "Show less"
                                onClicked: root.toggleGroup(group.modelData.key)
                            }
                            CircleButton {
                                size: 24
                                code: 0xF0156 // close
                                onClicked: Notifs.dismissGroup(group.modelData)
                            }
                        }
                    }

                    // the cards, as a phone stacks them: closed, the newest on top and the
                    // next two tucked behind it (a little smaller, their bottom edges
                    // showing); a click on the pile fans them out one under another
                    Item {
                        id: stack
                        width: parent.width
                        // each card's height, by index (they differ: one or more lines)
                        property var heights: []
                        function setHeight(i, h) {
                            const a = heights.slice();
                            a[i] = h;
                            heights = a;
                        }
                        // where card i sits once open: under the ones before it
                        function openY(i) {
                            let y = 0;
                            for (let k = 0; k < i; k++)
                                y += (heights[k] ?? 0) + 6;
                            return y;
                        }
                        readonly property real firstH: heights[0] ?? 0
                        height: group.open ? openY(group.modelData.items.length) - 6
                            : firstH + Math.min(group.more, 2) * 6
                        Behavior on height { Anim {} }

                        Repeater {
                            model: group.modelData.items.length
                            delegate: Rectangle {
                                id: cardBox
                                required property int index
                                readonly property var note: group.modelData.items[index]
                                readonly property bool hasDefault: note ? Notifs.defaultAction(note) !== null : false
                                // closed: behind the first, depth 1 and 2 (deeper ones hide)
                                readonly property int depth: Math.min(index, 3)
                                readonly property bool tucked: !group.open && index > 0

                                width: stack.width
                                height: card.implicitHeight + 24
                                onHeightChanged: stack.setHeight(index, height)
                                Component.onCompleted: stack.setHeight(index, height)
                                z: -index
                                // closed, its bottom edge peeks 6 px below the one in front
                                y: tucked ? stack.firstH - height + depth * 6 : stack.openY(index)
                                scale: tucked ? 1 - depth * 0.05 : 1
                                transformOrigin: Item.Bottom
                                opacity: tucked && index > 2 ? 0 : 1
                                Behavior on y { Anim {} }
                                Behavior on scale { Anim {} }
                                Behavior on opacity { NumberAnimation { duration: Motion.fade } }

                                // concentric with the picture: its radius plus the 12 px gap
                                radius: Appearance.geist ? Appearance.corner(18) : card.x + card.faceSize / 2
                                // the ones behind are a shade darker, like a real pile
                                color: tucked ? (depth === 1 ? Appearance.m3.surfaceContainerLow : Appearance.m3.surfaceContainerLowest) : Appearance.m3.surfaceContainer
                                border.width: tucked || Appearance.geist ? 1 : 0
                                border.color: Appearance.geist ? Appearance.m3.outlineVariant : Appearance.m3.surfaceContainerHigh
                                Behavior on color { ColorAnimation { duration: Motion.fade } }

                                // a closed pile opens on a click anywhere on it; an open card
                                // runs its default action (the app takes you to what it was about)
                                MouseArea {
                                    anchors.fill: parent
                                    readonly property bool opens: !group.open && group.more > 0
                                    enabled: opens || cardBox.hasDefault
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (opens)
                                            root.toggleGroup(group.modelData.key);
                                        else
                                            Notifs.activate(cardBox.note);
                                    }
                                }
                                NotifCard {
                                    id: card
                                    x: 12
                                    y: 12
                                    width: parent.width - 24
                                    notification: cardBox.note
                                    now: root.now
                                    expanded: true
                                    showApp: false
                                    // the cards behind show only their edge: nothing to read or press
                                    opacity: cardBox.tucked ? 0 : 1
                                    enabled: !cardBox.tucked
                                    Behavior on opacity { NumberAnimation { duration: Motion.fade } }
                                }
                            }
                        }
                    }
                }
            }
        }

    }

    // nothing left (over the list, centred in its area)
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: rule.y + 15 + (root.listH - height) / 2
            visible: Notifs.count === 0
            spacing: 6
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                code: 0xF009B // bell-off
                font.pixelSize: 22
                color: Appearance.m3.outline
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Nothing here"
                color: Appearance.m3.outline
            }
    }
}
