import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Notifications panel: everything still around, newest first, each with its
// actions and ×; Clear all in the header. Opening it marks them seen. (Focus mode,
// toggled from the dashboard, keeps them from popping up.)
Item {
    id: root

    required property string output

    readonly property real listH: Math.max(96, Math.min(380, listCol.implicitHeight))
    property real now: Date.now()

    implicitWidth: 470
    implicitHeight: header.height + 14 + 1 + 14 + listH

    onVisibleChanged: if (visible) {
        Notifs.markSeen();
        now = Date.now();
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
            spacing: 8

            Repeater {
                model: Notifs.list
                delegate: Rectangle {
                    id: cardBox
                    required property var modelData
                    readonly property bool hasDefault: Notifs.defaultAction(modelData) !== null
                    width: listCol.width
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
