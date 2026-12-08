import QtQuick
import Quickshell.Networking
import qs.config
import qs.components
import qs.services

// Network panel, in the control center's look: tiles for Ethernet and Wi-Fi (the
// radio), the live figures as small pill cards, the Wi-Fi networks around (scanning
// while this is open): a click connects (a secured one asks for its password in the
// row), a connected or saved one offers Disconnect / Forget; and the DNS provider.
// NetStats only measures while this is open.
Item {
    id: root

    required property string output
    property bool shown: false // set by the island while this panel is the stage

    readonly property int gap: 8
    readonly property var wifi: Net.wifiDevice
    readonly property bool hasWifi: wifi !== null
    // the networks around: connected first, then saved ones, then by signal
    readonly property var networks: (wifi?.networks?.values ?? []).slice().sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))
    property string selected: ""   // the network whose row is open (password, actions)
    property string failed: ""     // the last network that failed to connect, and why
    property string failReason: ""

    implicitWidth: 480
    implicitHeight: col.implicitHeight

    onShownChanged: if (!shown) {
        selected = "";
        failed = "";
    }

    Binding {
        when: root.shown
        target: NetStats
        property: "active"
        value: true
    }
    // look for networks while this is open
    Binding {
        when: root.shown && root.hasWifi && Net.wifiEnabled
        target: root.wifi
        property: "scannerEnabled"
        value: true
    }

    function signalIcon(s) {
        return s > 0.75 ? 0xF0925 : s > 0.5 ? 0xF0922 : s > 0.25 ? 0xF091F : 0xF092F;
    }
    function secured(n) {
        return n.security !== undefined && n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe;
    }
    function reasonText(r) {
        return r === ConnectionFailReason.NoSecrets || r === ConnectionFailReason.WifiAuthTimeout ? "Wrong password?"
            : r === ConnectionFailReason.WifiNetworkLost ? "The network went away"
            : "Couldn't connect";
    }

    Column {
        id: col
        width: parent.width
        spacing: 12

        PanelHeader {
            width: parent.width
            back: true
            output: root.output
            code: Net.icon
            title: Net.kind === "wired" ? "Ethernet" : Net.kind === "wifi" ? Net.label : "Offline"
            subtitle: Net.kind === "none" ? "Off the grid" : NetStats.rxRate + NetStats.txRate > 1e6 ? "Hauling bytes" : "Idling along"

            // speed test (download)
            MouseArea {
                id: speed
                width: speedRow.implicitWidth + 22
                height: 32
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: !NetStats.speedBusy && Net.kind !== "none"
                onClicked: NetStats.startSpeedTest()
                Rectangle {
                    anchors.fill: parent
                    radius: Appearance.round(height)
                    color: NetStats.speedResult >= 0 && !NetStats.speedBusy ? Appearance.m3.primary
                        : speed.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                }
                Row {
                    id: speedRow
                    anchors.centerIn: parent
                    spacing: 7
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        code: 0xF04C5 // speedometer
                        font.pixelSize: 13
                        color: NetStats.speedResult >= 0 && !NetStats.speedBusy ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: NetStats.speedBusy ? "Testing…" : NetStats.speedResult >= 0 ? NetStats.formatBits(NetStats.speedResult) : "Speed test"
                        font.family: Appearance.font.mono
                        font.pixelSize: Appearance.font.small
                        color: NetStats.speedResult >= 0 && !NetStats.speedBusy ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
                    }
                }
            }
        }

        // ---- Ethernet and Wi-Fi ----
        Row {
            width: parent.width
            spacing: root.gap
            PanelTile {
                width: (parent.width - root.gap) / 2
                code: 0xF0200 // ethernet
                title: "Ethernet"
                subtitle: Net.wired ? (NetStats.ip || "Connected") : "Unplugged"
                lit: Net.wired !== null
                cursorShape: Qt.ArrowCursor
            }
            PanelTile {
                width: (parent.width - root.gap) / 2
                code: !root.hasWifi || !Net.wifiEnabled ? 0xF092E : 0xF0925 // wifi-off / wifi
                title: "Wi-Fi"
                subtitle: !root.hasWifi ? "No Wi-Fi adapter" : !Net.wifiEnabled ? "Off" : Net.wifiNetwork ? Net.wifiNetwork.name : "Not connected"
                lit: root.hasWifi && Net.wifiEnabled
                enabled: root.hasWifi
                onClicked: Net.setWifi(!Net.wifiEnabled)
            }
        }

        // ---- the live figures, as small pill cards ----
        Flow {
            width: parent.width
            spacing: root.gap
            FigureCard { width: (col.width - root.gap * 3) / 4; label: "Ping"; value: NetStats.ping >= 0 ? Math.round(NetStats.ping) + " ms" : "--"; warn: NetStats.ping > 100 }
            FigureCard { width: (col.width - root.gap * 3) / 4; label: "Loss"; value: Math.round(NetStats.loss * 100) + "%"; warn: NetStats.loss > 0 }
            FigureCard { width: (col.width - root.gap * 3) / 4; label: "Down"; value: NetStats.formatRate(NetStats.rxRate) }
            FigureCard { width: (col.width - root.gap * 3) / 4; label: "Up"; value: NetStats.formatRate(NetStats.txRate) }
            FigureCard { width: (col.width - root.gap) / 2; label: "Address"; value: NetStats.ip || "--" }
            FigureCard { width: (col.width - root.gap) / 2; label: "Gateway"; value: NetStats.gateway || "--" }
        }

        // ---- Wi-Fi networks ----
        Caps {
            visible: root.hasWifi && Net.wifiEnabled
            text: root.networks.length > 0 ? "Networks" : "Looking for networks…"
        }
        Column {
            visible: root.hasWifi && Net.wifiEnabled
            width: parent.width
            spacing: 4
            Repeater {
                model: root.networks
                delegate: Column {
                    id: net
                    required property var modelData
                    readonly property bool open: root.selected === modelData.name
                    readonly property bool busy: modelData.stateChanging
                    width: parent.width
                    spacing: 4

                    Connections {
                        target: net.modelData
                        function onConnectionFailed(reason) {
                            root.failed = net.modelData.name;
                            root.failReason = root.reasonText(reason);
                        }
                        function onConnectedChanged() {
                            if (net.modelData.connected && root.failed === net.modelData.name)
                                root.failed = "";
                        }
                    }

                    PillRow {
                        width: parent.width
                        code: root.signalIcon(net.modelData.signalStrength)
                        title: net.modelData.name
                        subtitle: net.busy ? "Connecting…"
                            : root.failed === net.modelData.name ? root.failReason
                            : net.modelData.connected ? "Connected"
                            : net.modelData.known ? "Saved"
                            : root.secured(net.modelData) ? "Secured" : "Open"
                        current: net.modelData.connected
                        onClicked: {
                            root.failed = "";
                            // a connected or saved one opens its actions; a new open one
                            // connects at once; a new secured one asks for its password
                            if (net.modelData.connected || net.modelData.known || root.secured(net.modelData))
                                root.selected = net.open ? "" : net.modelData.name;
                            else
                                net.modelData.connect();
                        }
                        Icon {
                            visible: root.secured(net.modelData) && !net.modelData.connected
                            anchors.verticalCenter: parent.verticalCenter
                            code: 0xF033E // lock
                            font.pixelSize: 13
                            color: Appearance.m3.outline
                        }
                    }

                    // its actions: connect a saved one, disconnect, forget
                    Row {
                        visible: net.open && (net.modelData.connected || net.modelData.known)
                        anchors.right: parent.right
                        spacing: 6
                        TextPill {
                            visible: !net.modelData.connected
                            text: "Connect"
                            lit: true
                            onClicked: {
                                net.modelData.connect();
                                root.selected = "";
                            }
                        }
                        TextPill {
                            visible: net.modelData.connected
                            text: "Disconnect"
                            onClicked: {
                                net.modelData.disconnect();
                                root.selected = "";
                            }
                        }
                        TextPill {
                            text: "Forget"
                            danger: true
                            onClicked: {
                                net.modelData.forget();
                                root.selected = "";
                            }
                        }
                    }

                    // a new secured network: its password, then Enter
                    Rectangle {
                        visible: net.open && !net.modelData.connected && !net.modelData.known && root.secured(net.modelData)
                        width: parent.width
                        height: 40
                        radius: Appearance.round(height)
                        color: Appearance.m3.surfaceContainerHigh
                        border.width: psk.activeFocus ? 1 : 0
                        border.color: Appearance.m3.outline
                        onVisibleChanged: if (visible) psk.forceActiveFocus()
                        Icon {
                            id: pskIcon
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            code: 0xF0306 // key
                            font.pixelSize: 14
                            color: Appearance.m3.outline
                        }
                        TextInput {
                            id: psk
                            anchors.left: pskIcon.right
                            anchors.leftMargin: 10
                            anchors.right: join.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            echoMode: TextInput.Password
                            passwordCharacter: "•"
                            clip: true
                            font.family: Appearance.font.family
                            font.pixelSize: Appearance.font.size
                            color: Appearance.m3.surfaceFg
                            onAccepted: join.go()
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: psk.text === ""
                                text: "Password for " + net.modelData.name
                                color: Appearance.m3.outline
                            }
                        }
                        TextPill {
                            id: join
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Connect"
                            lit: psk.text.length >= 8
                            function go() {
                                if (psk.text.length < 8)
                                    return;
                                net.modelData.connectWithPsk(psk.text);
                                psk.text = "";
                                root.selected = "";
                            }
                            onClicked: go()
                        }
                    }
                }
            }
        }

        // ---- DNS ----
        Caps { text: "DNS provider" }
        Segmented {
            segmentWidth: (col.width - 12) / 3
            model: [
                { key: "dhcp", label: "DHCP" },
                { key: "cloudflare", label: "Cloudflare" },
                { key: "google", label: "Google" }
            ]
            current: NetStats.dnsMode
            onPicked: key => NetStats.setDns(key)
        }
        StyledText {
            visible: NetStats.dnsError !== "" || NetStats.dnsMode === "custom"
            text: NetStats.dnsError || "Custom: " + NetStats.dnsServers
            color: NetStats.dnsError ? Appearance.m3.error : Appearance.m3.outline
            font.pixelSize: Appearance.font.small
        }
    }
}
