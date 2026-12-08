import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.components
import qs.services

// Power panel, in the control center's look: the laptop battery (when there is one) as
// a big pill gauge with its figures in pill cards, every device battery (mouse, pad,
// headset) as its own gauge (red when low), and the power profile as three tiles.
Item {
    id: root

    required property string output

    readonly property var dev: Battery.device
    readonly property int gap: 8

    implicitWidth: 470
    implicitHeight: col.implicitHeight

    readonly property var profiles: [
        { key: PowerProfile.PowerSaver, title: "Saver", code: 0xF032A },      // leaf
        { key: PowerProfile.Balanced, title: "Balanced", code: 0xF05D1 },
        { key: PowerProfile.Performance, title: "Performance", code: 0xF04C5 } // speedometer
    ]

    Column {
        id: col
        width: parent.width
        spacing: 12

        PanelHeader {
            width: parent.width
            back: true
            output: root.output
            code: Battery.present ? (Battery.charging ? 0xF0084 : 0xF0079) : 0xF06A5
            title: Battery.present ? "Battery" : "Power"
            subtitle: !Battery.present ? "On the wire" : Battery.charging ? "Filling up" : "Draining watts"

            StyledText {
                visible: Battery.present
                text: Math.round(Battery.percentage * 100) + "%"
                font.family: Appearance.font.mono
                font.pixelSize: 32
                font.weight: Font.DemiBold
                color: Battery.percentage < 0.15 && !Battery.charging ? Appearance.m3.error : Appearance.m3.surfaceFg
            }
        }

        // ---- the laptop battery ----
        PillSlider {
            visible: Battery.present
            width: parent.width
            height: 44
            enabled: false
            value: Battery.percentage
            warn: Battery.percentage < 0.15 && !Battery.charging
            code: Battery.charging ? 0xF0084 : 0xF0079
            title: Battery.charging ? "Charging" : "On battery"
            label: Battery.duration(Battery.charging ? root.dev?.timeToFull : root.dev?.timeToEmpty)
        }
        Flow {
            visible: Battery.present
            width: parent.width
            spacing: root.gap
            FigureCard { width: (col.width - root.gap * 3) / 4; label: "Size"; value: root.dev ? Math.round(root.dev.energyCapacity) + " Wh" : "--" }
            FigureCard { width: (col.width - root.gap * 3) / 4; label: "Health"; value: root.dev?.healthSupported ? Math.round(root.dev.healthPercentage) + "%" : "--"; warn: root.dev?.healthSupported && root.dev.healthPercentage < 70 }
            FigureCard { width: (col.width - root.gap * 3) / 4; label: Battery.charging ? "In" : "Out"; value: root.dev ? Math.abs(root.dev.changeRate).toFixed(1) + " W" : "--" }
            FigureCard { width: (col.width - root.gap * 3) / 4; label: Battery.charging ? "To full" : "Left"; value: Battery.duration(Battery.charging ? root.dev?.timeToFull : root.dev?.timeToEmpty) }
        }

        // ---- device batteries ----
        Caps { text: "Devices" }
        StyledText {
            visible: Battery.peripherals.length === 0
            text: "No device batteries"
            color: Appearance.m3.outline
            font.pixelSize: Appearance.font.small
            leftPadding: 4
        }
        Column {
            width: parent.width
            spacing: root.gap
            Repeater {
                model: Battery.peripherals
                delegate: Row {
                    id: per
                    required property var modelData
                    readonly property bool low: modelData.percentage < 0.15
                    width: parent.width
                    spacing: root.gap
                    Rectangle {
                        width: 40
                        height: 40
                        radius: Appearance.corner(20)
                        color: per.low ? Appearance.m3.errorContainer : Appearance.m3.surfaceContainerHigh
                        Icon {
                            anchors.centerIn: parent
                            code: Battery.deviceIcon(per.modelData)
                            font.pixelSize: 16
                            color: per.low ? Appearance.m3.errorContainerFg : Appearance.m3.surfaceFg
                        }
                    }
                    PillSlider {
                        width: parent.width - 40 - root.gap
                        height: 40
                        enabled: false
                        value: per.modelData.percentage
                        warn: per.low
                        title: Battery.deviceName(per.modelData)
                        label: Math.round(per.modelData.percentage * 100) + "%"
                    }
                }
            }
        }

        // ---- the power profile ----
        Caps { text: "Power profile" }
        Row {
            width: parent.width
            spacing: root.gap
            Repeater {
                model: root.profiles
                delegate: PanelTile {
                    required property var modelData
                    width: (col.width - root.gap * 2) / 3
                    height: 52
                    code: modelData.code
                    title: modelData.title
                    lit: PowerProfiles.profile === modelData.key
                    onClicked: PowerProfiles.profile = modelData.key
                }
            }
        }
    }
}
