import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Notifications panel: everything still around, grouped by app (the app with the
// newest first), each group showing its newest card over a small pile until "N more"
// opens it, with × for the whole group; each card has its actions and ×; Clear all
// in the header. Opening it marks them seen. (Focus mode,
// toggled from the dashboard, keeps them from popping up.)
Item {
    id: root

    required property string output

    readonly property real listH: Math.max(96, Math.min(380, listCol.implicitHeight))
    property real now: Date.now()
    // the groups opened with "N more" (by app key); closed again when the panel closes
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
                    radius: height / 2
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
            // fold into a stack underneath until "N more" opens them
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
                                visible: group.more > 0
                                height: 24
                                text: group.open ? "Show less" : group.more + " more"
                                onClicked: root.toggleGroup(group.modelData.key)
                            }
                            CircleButton {
                                size: 24
                                code: 0xF0156 // close
                                onClicked: Notifs.dismissGroup(group.modelData)
                            }
                        }
                    }

                    // the cards: the newest, or all of them once open
                    Item {
                        width: parent.width
                        // a closed group with more under it shows the edges of a pile
                        height: cards.implicitHeight + (!group.open && group.more > 0 ? Math.min(group.more, 2) * 5 : 0)
                        Behavior on height { Anim {} }

                        Repeater {
                            model: !group.open && group.more > 0 ? Math.min(group.more, 2) : 0
                            Rectangle {
                                required property int index
                                z: -1 - index
                                x: 12 * (index + 1)
                                width: parent.width - 24 * (index + 1)
                                y: cards.implicitHeight - height + 5 * (index + 1)
                                height: 30
                                radius: 15
                                color: index === 0 ? Appearance.m3.surfaceContainerLow : Appearance.m3.surfaceContainerLowest
                                border.width: 1
                                border.color: Appearance.m3.surfaceContainerHigh
                            }
                        }

                        Column {
                            id: cards
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: group.open ? group.modelData.items : group.modelData.items.slice(0, 1)
                                delegate: Rectangle {
                                    id: cardBox
                                    required property var modelData
                                    readonly property bool hasDefault: Notifs.defaultAction(modelData) !== null
                                    width: cards.width
                                    height: card.implicitHeight + 24
                                    // concentric with the picture: its radius plus the 12 px gap
                                    radius: card.x + card.faceSize / 2
                                    color: Appearance.m3.surfaceContainer
                                    // a click runs its default action (the app takes you to what it was about)
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: cardBox.hasDefault
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Notifs.activate(cardBox.modelData)
                                    }
                                    NotifCard {
                                        id: card
                                        x: 12
                                        y: 12
                                        width: parent.width - 24
                                        notification: parent.modelData
                                        now: root.now
                                        expanded: true
                                        showApp: false
                                    }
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
