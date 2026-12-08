import QtQuick
import Quickshell.Bluetooth
import qs.config
import qs.components
import qs.services

// Bluetooth panel, in the control center's look: tiles for the radio and for a scan,
// the paired devices as pills (a click connects; ⋯ offers Disconnect / Forget; the
// battery when the device tells it), and, while scanning, what is nearby (a click
// pairs). Scanning stops when the panel goes away.
Item {
    id: root

    required property string output

    readonly property int gap: 8
    property string selected: "" // the device whose actions are open (its address)

    implicitWidth: 460
    implicitHeight: col.implicitHeight

    onVisibleChanged: if (!visible) {
        Bt.setDiscovering(false);
        selected = "";
    }

    Column {
        id: col
        width: parent.width
        spacing: 12

        PanelHeader {
            width: parent.width
            back: true
            output: root.output
            code: Bt.stateIcon
            title: "Bluetooth"
            subtitle: !Bt.available ? "No adapter" : !Bt.enabled ? "Radio silent" : Bt.connected.length > 0 ? "Linked up" : "Listening"
        }

        // ---- the radio and a scan ----
        Row {
            width: parent.width
            spacing: root.gap
            PanelTile {
                width: (parent.width - root.gap) / 2
                code: Bt.enabled ? 0xF00AF : 0xF00B2 // bluetooth / bluetooth-off
                title: "Bluetooth"
                subtitle: !Bt.available ? "No adapter" : !Bt.enabled ? "Off"
                    : Bt.connected.length === 0 ? "Nothing connected"
                    : Bt.connected.length === 1 ? Bt.connected[0].name : Bt.connected.length + " connected"
                lit: Bt.enabled
                enabled: Bt.available
                onClicked: Bt.setEnabled(!Bt.enabled)
            }
            PanelTile {
                width: (parent.width - root.gap) / 2
                code: 0xF0349 // magnify
                title: "Scan"
                subtitle: Bt.discovering ? "Looking around…" : "Find new devices"
                lit: Bt.discovering
                busy: Bt.discovering
                enabled: Bt.enabled
                opacity: Bt.enabled ? 1 : 0.5
                onClicked: Bt.setDiscovering(!Bt.discovering)
            }
        }

        // ---- paired ----
        Caps { text: "Paired" }
        StyledText {
            visible: Bt.paired.length === 0
            text: !Bt.available ? "No Bluetooth adapter on this computer" : Bt.enabled ? "No paired devices yet: scan to find one" : "Bluetooth is off"
            color: Appearance.m3.outline
            font.pixelSize: Appearance.font.small
            leftPadding: 4
        }
        Column {
            width: parent.width
            spacing: 4
            Repeater {
                model: Bt.paired
                delegate: Column {
                    id: dev
                    required property var modelData
                    readonly property bool open: root.selected === modelData.address
                    width: parent.width
                    spacing: 4

                    PillRow {
                        width: parent.width
                        code: Bt.icon(dev.modelData)
                        title: dev.modelData.name
                        subtitle: dev.modelData.state === BluetoothDeviceState.Connecting ? "Connecting…"
                            : dev.modelData.connected ? "Connected" : "Not connected"
                        current: dev.modelData.connected
                        onClicked: {
                            if (!dev.modelData.connected)
                                dev.modelData.connect();
                            else
                                root.selected = dev.open ? "" : dev.modelData.address;
                        }
                        // the battery, when the device tells it
                        Rectangle {
                            visible: dev.modelData.batteryAvailable
                            anchors.verticalCenter: parent.verticalCenter
                            width: batt.implicitWidth + 16
                            height: 22
                            radius: Appearance.corner(11)
                            color: Appearance.m3.surfaceContainerHigh
                            StyledText {
                                id: batt
                                anchors.centerIn: parent
                                text: Math.round(dev.modelData.battery * 100) + "%"
                                font.family: Appearance.font.mono
                                font.pixelSize: 10
                                color: dev.modelData.battery < 0.2 ? Appearance.m3.error : Appearance.m3.surfaceVariantFg
                            }
                        }
                        CircleButton {
                            size: 28
                            code: 0xF01D8 // dots-horizontal
                            lit: dev.open
                            onClicked: root.selected = dev.open ? "" : dev.modelData.address
                        }
                    }
                    Row {
                        visible: dev.open
                        anchors.right: parent.right
                        spacing: 6
                        TextPill {
                            visible: dev.modelData.connected
                            text: "Disconnect"
                            onClicked: {
                                dev.modelData.disconnect();
                                root.selected = "";
                            }
                        }
                        TextPill {
                            visible: !dev.modelData.connected
                            text: "Connect"
                            lit: true
                            onClicked: {
                                dev.modelData.connect();
                                root.selected = "";
                            }
                        }
                        TextPill {
                            text: "Forget"
                            danger: true
                            onClicked: {
                                dev.modelData.forget();
                                root.selected = "";
                            }
                        }
                    }
                }
            }
        }

        // ---- nearby, while scanning ----
        Caps {
            visible: Bt.discovering
            text: "Nearby"
        }
        StyledText {
            visible: Bt.discovering && Bt.nearby.length === 0
            text: "Looking around…"
            color: Appearance.m3.outline
            font.pixelSize: Appearance.font.small
            leftPadding: 4
        }
        Column {
            visible: Bt.discovering
            width: parent.width
            spacing: 4
            Repeater {
                model: Bt.nearby
                delegate: PillRow {
                    required property var modelData
                    width: parent.width
                    code: Bt.icon(modelData)
                    title: modelData.name
                    subtitle: modelData.pairing ? "Pairing…" : "Click to pair"
                    onClicked: if (!modelData.pairing) modelData.pair()
                }
            }
        }
    }
}
