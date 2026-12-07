import QtQuick
import qs.config
import qs.components
import qs.services

// Bluetooth panel (after bluebooth.jpeg): a switch in the header, the paired
// devices (the connected ones filled, with × to disconnect; click another to
// connect) and, while scanning, what is nearby (click to pair).
Item {
    id: root

    required property string output

    implicitWidth: 460
    implicitHeight: col.implicitHeight

    // stop scanning when the panel goes away
    onVisibleChanged: if (!visible) Bt.setDiscovering(false)

    Column {
        id: col
        width: parent.width
        spacing: 14

        PanelHeader {
            width: parent.width
            back: true
            output: root.output
            code: Bt.stateIcon
            title: "Bluetooth"
            subtitle: !Bt.available ? "No adapter" : !Bt.enabled ? "Radio silent" : Bt.connected.length > 0 ? "Linked up" : "Listening"

            Toggle {
                enabled: Bt.available
                checked: Bt.enabled
                onToggled: Bt.setEnabled(!Bt.enabled)
            }
        }

        Rule { width: parent.width }

        Item {
            width: parent.width
            height: 18
            Caps {
                anchors.verticalCenter: parent.verticalCenter
                text: "Paired"
            }
            MouseArea {
                id: scan
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: scanText.implicitWidth + 8
                height: 20
                visible: Bt.enabled
                cursorShape: Qt.PointingHandCursor
                onClicked: Bt.setDiscovering(!Bt.discovering)
                Caps {
                    id: scanText
                    anchors.centerIn: parent
                    text: Bt.discovering ? "Scanning…" : "Scan"
                    color: Bt.discovering ? Appearance.m3.surfaceFg : Appearance.m3.outline
                }
            }
        }

        Column {
            width: parent.width
            spacing: 4
            Repeater {
                model: Bt.paired
                delegate: Device {}
            }
            StyledText {
                visible: Bt.paired.length === 0
                text: Bt.enabled ? "No paired devices" : "Bluetooth is off"
                color: Appearance.m3.outline
                font.pixelSize: Appearance.font.small
                leftPadding: 4
            }
        }

        Caps {
            visible: Bt.discovering
            text: "Nearby"
        }
        Column {
            visible: Bt.discovering
            width: parent.width
            spacing: 4
            Repeater {
                model: Bt.nearby
                delegate: Device {}
            }
            StyledText {
                visible: Bt.nearby.length === 0
                text: "Looking for devices in pairing mode…"
                color: Appearance.m3.outline
                font.pixelSize: Appearance.font.small
                leftPadding: 4
            }
        }
    }

    component Device: MouseArea {
        id: dev
        required property var modelData
        readonly property bool on_: modelData.connected

        width: col.width
        height: 40
        hoverEnabled: true
        cursorShape: on_ ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: {
            if (on_)
                return;
            if (modelData.paired || modelData.bonded)
                modelData.connect();
            else
                modelData.pair();
        }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: dev.on_ ? Appearance.m3.surfaceContainerHighest : dev.containsMouse ? Appearance.tracing.mantle : "transparent"
        }
        Icon {
            id: devIcon
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            code: Bt.icon(dev.modelData)
            font.pixelSize: 15
            color: dev.on_ ? Appearance.m3.surfaceFg : Appearance.m3.outline
        }
        StyledText {
            anchors.left: devIcon.right
            anchors.leftMargin: 10
            anchors.right: close.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: dev.modelData.name
            elide: Text.ElideRight
            font.family: Appearance.font.mono
            font.pixelSize: Appearance.font.small
            color: dev.on_ ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
        }
        MouseArea {
            id: close
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            visible: dev.on_
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: dev.modelData.disconnect()
            Rectangle {
                anchors.fill: parent
                radius: 14
                color: close.containsMouse ? Appearance.m3.surfaceContainerHighest : "transparent"
            }
            Icon {
                anchors.centerIn: parent
                code: 0xF0156 // close
                font.pixelSize: 13
                color: Appearance.m3.surfaceVariantFg
            }
        }
    }
}
