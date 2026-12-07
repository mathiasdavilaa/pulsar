import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.config
import qs.components
import qs.services

// Bar mode content: the same pieces as the island, spread across the screen.
// Clicking the clock morphs the bar into the island dashboard.
Item {
    id: root

    required property string output
    property real rightReserve: 0 // room kept free at the right end
    readonly property var win: Niri.activeWindowOn(output)

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ---- left ----
    Row {
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        WorkspaceDots {
            anchors.verticalCenter: parent.verticalCenter
            output: root.output
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7
            visible: root.win !== null
            AppIcon {
                anchors.verticalCenter: parent.verticalCenter
                appId: root.win?.app_id ?? ""
                size: 15
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 320)
                text: root.win?.title ?? ""
                elide: Text.ElideRight
                color: Appearance.m3.surfaceVariantFg
            }
        }
    }

    // ---- center: clock ----
    MouseArea {
        id: clockArea
        anchors.centerIn: parent
        width: clockRow.implicitWidth + 24
        height: 24
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.toggleDashboard(root.output)

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: clockArea.containsMouse ? Appearance.m3.surfaceContainerHigh : "transparent"
            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }

        Row {
            id: clockRow
            anchors.centerIn: parent
            spacing: 8
            StyledText {
                id: t
                text: Appearance.locale.toString(clock.date, Settings.timeFormat)
                font.pixelSize: 14
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            StyledText {
                anchors.baseline: t.baseline
                text: Appearance.locale.toString(clock.date, "ddd, MMM d")
                color: Appearance.m3.surfaceVariantFg
                font.pixelSize: Appearance.font.small
            }
        }
    }

    // ---- right ----
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 14 + root.rightReserve
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: Media.active
            spacing: 6
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                code: Media.playing ? 0xF03E4 : 0xF040A
                color: Appearance.m3.primary
                font.pixelSize: 12
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 220)
                text: Media.title
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.small
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Repeater {
                model: SystemTray.items
                delegate: MouseArea {
                    id: trayItem
                    required property SystemTrayItem modelData
                    width: 18
                    height: 18
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.LeftButton && !modelData.onlyMenu)
                            modelData.activate();
                        else if (mouse.button === Qt.MiddleButton)
                            modelData.secondaryActivate();
                        else if (modelData.hasMenu)
                            menu.open();
                    }
                    IconImage {
                        anchors.fill: parent
                        source: trayItem.modelData.icon
                    }
                    QsMenuAnchor {
                        id: menu
                        menu: trayItem.modelData.menu
                        anchor.item: trayItem
                        anchor.edges: Edges.Bottom
                        anchor.gravity: Edges.Bottom
                    }
                }
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 9
            Icon {
                code: Net.icon
                font.pixelSize: 13
                color: Net.kind === "none" ? Appearance.m3.outline : Appearance.m3.surfaceFg
            }
            MouseArea {
                width: volRow.implicitWidth
                height: volRow.implicitHeight
                visible: Audio.ready
                onClicked: Audio.toggleMute()
                onWheel: wheel => Audio.setVolume(Audio.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
                Row {
                    id: volRow
                    spacing: 4
                    Icon {
                        code: Audio.icon
                        font.pixelSize: 13
                        color: Audio.muted ? Appearance.m3.outline : Appearance.m3.surfaceFg
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(Audio.volume * 100) + "%"
                        font.pixelSize: 11
                        font.features: { "tnum": 1 }
                    }
                }
            }
            BatteryBadges {
                iconSize: 12
                textSize: 11
            }
        }
    }
}
