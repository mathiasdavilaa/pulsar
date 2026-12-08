import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The island on hover, drawn the Zenith way: a row of pill groups like Zenith's
// dock (workspaces, the agents button, the clock, the playing track, the
// notifications bell, status), each its own tonal container inside the notch.
Item {
    id: root

    required property string output
    readonly property var win: Niri.activeWindowOn(output)
    readonly property int groupH: 44

    implicitWidth: row.implicitWidth
    implicitHeight: Appearance.island.peekH

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8

        // ---- focused app + workspaces ----
        Group {
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                AppIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    appId: root.win?.app_id ?? ""
                    size: 18
                    visible: root.win !== null
                }
                WorkspaceDots {
                    anchors.verticalCenter: parent.verticalCenter
                    output: root.output
                    slot: 16
                    cookieSize: 18
                }
            }
        }

        // ---- agents: what's left of the tightest plan window, as a cookie ring around
        // sparkles; opens the agents panel ----
        MouseArea {
            id: agentsBtn
            width: root.groupH
            height: root.groupH
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.open(root.output, "agents")

            Rectangle {
                anchors.fill: parent
                radius: Appearance.round(width)
                color: agentsBtn.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                Behavior on color { ColorAnimation { duration: Motion.hover } }
            }
            CookieRing {
                anchors.fill: parent
                anchors.margins: 4
                visible: Agents.ready
                value: Agents.lowest / 100
                thickness: 2.5
                color: Agents.lowest < 15 ? Appearance.m3.error : Appearance.m3.primary
            }
            Icon {
                anchors.centerIn: parent
                code: 0xF0674 // sparkles
                font.pixelSize: 14
                color: Agents.ready ? Appearance.m3.surfaceFg : Appearance.m3.outline
            }
        }

        // ---- clock: the bright centerpiece ----
        Rectangle {
            width: clockCol.implicitWidth + 32
            height: root.groupH
            radius: Appearance.round(height)
            color: Appearance.m3.primary

            Row {
                id: clockCol
                anchors.centerIn: parent
                spacing: 8
                StyledText {
                    id: time
                    text: Appearance.locale.toString(clock.date, Settings.timeFormat)
                    color: Appearance.m3.primaryFg
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                StyledText {
                    anchors.baseline: time.baseline
                    text: Appearance.locale.toString(clock.date, "ddd d")
                    color: Appearance.m3.primaryFg
                    opacity: 0.7
                    font.pixelSize: Appearance.font.small
                    font.weight: Font.Medium
                }
            }
        }

        // ---- the playing track ----
        Group {
            visible: Media.active
            // art and play button are circles: concentric with the group's round ends
            leftPad: 8
            rightPad: 6

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                ClippingRectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    id: peekArt
                    radius: Appearance.corner(14)
                    color: Appearance.m3.surfaceContainerHighest
                    Image {
                        anchors.fill: parent
                        source: Media.art
                        sourceSize: Qt.size(56, 56)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // spins while playing, like a record
                    RotationAnimation on rotation {
                        running: Media.playing && !Appearance.geist
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 8000
                    }
                    // (Geist: still, upright)
                    Binding {
                        target: peekArt
                        property: "rotation"
                        value: 0
                        when: Appearance.geist
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 130
                    StyledText {
                        width: parent.width
                        text: Media.title
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.small
                        font.weight: Font.Medium
                    }
                    StyledText {
                        width: parent.width
                        visible: text !== ""
                        text: Media.artist
                        elide: Text.ElideRight
                        color: Appearance.m3.surfaceVariantFg
                        font.pixelSize: 11
                    }
                }
                MouseArea {
                    id: play
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Media.toggle()
                    Rectangle {
                        anchors.fill: parent
                        radius: play.pressed ? 10 : 16
                        color: Appearance.m3.primary
                        Behavior on radius { Anim {} }
                    }
                    Icon {
                        anchors.centerIn: parent
                        code: Media.playing ? 0xF03E4 : 0xF040A // pause / play
                        font.pixelSize: 15
                        color: Appearance.m3.primaryFg
                    }
                }
            }
        }

        // ---- notifications: lit with a count while some are unseen; opens the panel ----
        MouseArea {
            id: bell
            readonly property bool lit: Notifs.unseen > 0
            width: lit ? bellRow.implicitWidth + 28 : root.groupH
            height: root.groupH
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.open(root.output, "notifications")
            Behavior on width { Anim {} }

            Rectangle {
                anchors.fill: parent
                radius: Appearance.round(height)
                color: bell.lit ? (bell.containsMouse ? Appearance.color.accentHover : Appearance.m3.primary)
                    : bell.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                Behavior on color { ColorAnimation { duration: Motion.hover } }
            }
            Row {
                id: bellRow
                anchors.centerIn: parent
                spacing: 6
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    code: ShellState.focus ? 0xF009B : 0xF009A // bell-off / bell
                    font.pixelSize: 15
                    color: bell.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: bell.lit
                    text: Notifs.unseen
                    font.family: Appearance.font.mono
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Appearance.m3.primaryFg
                }
            }
        }

        // ---- status ----
        Group {
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    code: Net.icon
                    font.pixelSize: 14
                    color: Net.kind === "none" ? Appearance.m3.outline : Appearance.m3.surfaceFg
                }
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    code: Bt.stateIcon
                    font.pixelSize: 14
                    color: Bt.enabled ? Appearance.m3.surfaceFg : Appearance.m3.outline
                }
                BatteryBadges {
                    anchors.verticalCenter: parent.verticalCenter
                    iconSize: 13
                    textSize: 11
                }
            }
        }
    }

    // a tonal pill around a group of things
    component Group: Rectangle {
        default property alias content: inner.data
        property int leftPad: 16
        property int rightPad: 16

        width: inner.childrenRect.width + leftPad + rightPad
        height: root.groupH
        radius: Appearance.round(height)
        color: Appearance.m3.surfaceContainerHigh

        Item {
            id: inner
            x: parent.leftPad
            width: childrenRect.width
            height: parent.height
        }
    }

}
