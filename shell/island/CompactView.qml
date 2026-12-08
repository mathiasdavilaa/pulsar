import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// The island at rest (saneAspect's compact notch, Zenith colors): workspace dots
// on the left, the time centered and, on the right, a small bell while
// notifications wait unseen. No status icons otherwise; the notch
// keeps a fixed width so it doesn't jitter as workspaces come and go.
Item {
    id: root

    required property string output

    implicitWidth: 200
    implicitHeight: Appearance.island.compactH

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    WorkspaceDots {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        output: root.output
        slot: 14
        cookieSize: 16
    }

    StyledText {
        anchors.centerIn: parent
        text: Appearance.locale.toString(clock.date, Settings.timeFormat)
        font.pixelSize: 14
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }

    // on the right: a small bell while notifications wait unseen (gone once the panel
    // is opened), then the laptop's battery when there is one (never a device's)
    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        Icon {
            readonly property bool lit: Notifs.unseen > 0
            anchors.verticalCenter: parent.verticalCenter
            code: 0xF009A // bell
            font.pixelSize: 11
            color: Appearance.m3.surfaceFg
            opacity: lit ? 1 : 0
            scale: lit ? 1 : 0.6
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Motion.fade } }
            Behavior on scale { Anim {} }
        }

        // the battery: its level, then a small drawn cell that fills up (the accent
        // while charging, the error colour when low and on battery)
        Row {
            id: batt
            visible: Battery.present
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            readonly property bool low: Battery.percentage < 0.15 && !Battery.charging
            readonly property color tint: low ? Appearance.m3.error : Battery.charging ? Appearance.m3.primary : Appearance.m3.surfaceFg

            // charging: a small bolt (Tracing's accent is white, so colour alone won't say it)
            Icon {
                visible: Battery.charging
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF140B // lightning-bolt
                font.pixelSize: 9
                color: Appearance.m3.primary
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(Battery.percentage * 100)
                font.family: Appearance.font.mono
                font.pixelSize: 10
                font.weight: Font.Medium
                font.features: { "tnum": 1 }
                color: batt.low ? Appearance.m3.error : Appearance.m3.surfaceVariantFg
            }
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 10
                Rectangle {
                    id: cell
                    width: 18
                    height: 10
                    radius: 3
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(batt.tint, 0.55)
                    Rectangle {
                        x: 2
                        y: 2
                        width: Math.max(1.5, (cell.width - 4) * Battery.percentage)
                        height: cell.height - 4
                        radius: 1.5
                        color: batt.tint
                        Behavior on width { Anim {} }
                    }
                }
                // the nub
                Rectangle {
                    x: cell.width + 0.5
                    anchors.verticalCenter: cell.verticalCenter
                    width: 1.5
                    height: 4
                    radius: 1
                    color: Qt.alpha(batt.tint, 0.55)
                }
            }
        }
    }
}
