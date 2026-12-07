import QtQuick
import qs.config
import qs.services

// Compact battery readout: the laptop battery (if any) and every connected
// device that reports one (mouse, headset...), as "icon 25%".
Row {
    id: root

    property int iconSize: 13
    property int textSize: Appearance.font.small

    spacing: 10

    Row {
        visible: Battery.present
        spacing: 4
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            code: Battery.charging ? 0xF0084 : 0xF0079
            font.pixelSize: root.iconSize
            color: Battery.percentage < 0.15 && !Battery.charging ? Appearance.m3.error : Appearance.m3.surfaceFg
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(Battery.percentage * 100) + "%"
            font.pixelSize: root.textSize
            font.features: { "tnum": 1 }
        }
    }

    Repeater {
        model: Battery.peripherals

        delegate: Row {
            id: dev
            required property var modelData
            spacing: 4

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                code: Battery.deviceIcon(dev.modelData)
                font.pixelSize: root.iconSize
                color: dev.modelData.percentage < 0.15 ? Appearance.m3.error : Appearance.m3.surfaceVariantFg
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(dev.modelData.percentage * 100) + "%"
                color: dev.modelData.percentage < 0.15 ? Appearance.m3.error : Appearance.m3.surfaceVariantFg
                font.pixelSize: root.textSize
                font.features: { "tnum": 1 }
            }
        }
    }
}
