import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.components
import qs.services

// Power panel (after battery.jpeg): the laptop battery when there is one (big
// figure, bar, a data grid), every device battery as its own bar, and the power
// profile as outlined segments.
Item {
    id: root

    required property string output

    readonly property var dev: Battery.device

    implicitWidth: 470
    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: 14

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

        // ---- laptop battery ----
        Meter {
            visible: Battery.present
            width: parent.width
            implicitHeight: 8
            value: Battery.percentage
            warn: Battery.percentage < 0.15 && !Battery.charging
        }
        Grid {
            visible: Battery.present
            columns: 2
            columnSpacing: 28
            rowSpacing: 6
            Datum { label: "Battery size"; value: root.dev ? Math.round(root.dev.energyCapacity) + "Wh" : "--" }
            Datum { label: Battery.charging ? "Time to full" : "Time left"; value: Battery.duration(Battery.charging ? root.dev?.timeToFull : root.dev?.timeToEmpty) }
            Datum { label: "Health"; value: root.dev?.healthSupported ? Math.round(root.dev.healthPercentage) + "%" : "--" }
            Datum { label: Battery.charging ? "Charging" : "Discharging"; value: root.dev ? Math.abs(root.dev.changeRate).toFixed(1) + "W" : "--" }
        }

        Rule {
            visible: Battery.present
            width: parent.width
        }

        // ---- devices ----
        Caps { text: "Devices" }
        Column {
            width: parent.width
            spacing: 10
            Repeater {
                model: Battery.peripherals
                delegate: Row {
                    id: per
                    required property var modelData
                    readonly property bool low: modelData.percentage < 0.15
                    width: col.width
                    spacing: 10
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        code: Battery.deviceIcon(per.modelData)
                        font.pixelSize: 14
                        color: per.low ? Appearance.m3.error : Appearance.m3.surfaceFg
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 150
                        text: Battery.deviceName(per.modelData)
                        elide: Text.ElideRight
                        font.family: Appearance.font.mono
                        font.pixelSize: Appearance.font.small
                        color: Appearance.m3.surfaceVariantFg
                    }
                    Meter {
                        anchors.verticalCenter: parent.verticalCenter
                        width: col.width - 18 - 150 - 46 - 30
                        value: per.modelData.percentage
                        warn: per.low
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 46
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(per.modelData.percentage * 100) + "%"
                        font.family: Appearance.font.mono
                        font.pixelSize: Appearance.font.small
                        color: per.low ? Appearance.m3.error : Appearance.m3.surfaceFg
                    }
                }
            }
            StyledText {
                visible: Battery.peripherals.length === 0
                text: "No device batteries"
                color: Appearance.m3.outline
                font.pixelSize: Appearance.font.small
            }
        }

        Rule { width: parent.width }

        // ---- power profile ----
        Caps { text: "Power profile" }
        Segmented {
            segmentWidth: (col.width - 12) / 3
            model: [
                { key: "saver", label: "Power-saver", code: 0xF032A },
                { key: "balanced", label: "Balanced", code: 0xF05D1 },
                { key: "performance", label: "Performance", code: 0xF04C5 }
            ]
            current: PowerProfiles.profile === PowerProfile.PowerSaver ? "saver"
                : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
            onPicked: key => PowerProfiles.profile = key === "saver" ? PowerProfile.PowerSaver
                : key === "performance" ? PowerProfile.Performance : PowerProfile.Balanced
        }
    }

    // "Label ........ value" in mono, like the reference's data grid
    component Datum: Row {
        property string label
        property string value
        width: (col.width - 28) / 2
        StyledText {
            width: parent.width - val.width
            text: parent.label
            font.family: Appearance.font.mono
            font.pixelSize: Appearance.font.small
            color: Appearance.m3.surfaceVariantFg
        }
        StyledText {
            id: val
            text: parent.value
            font.family: Appearance.font.mono
            font.pixelSize: Appearance.font.small
        }
    }
}
