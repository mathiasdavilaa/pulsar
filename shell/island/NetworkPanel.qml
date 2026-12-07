import QtQuick
import qs.config
import qs.components
import qs.services

// Network panel (after wifi.jpeg): the connection as title, a speed test in the
// header, a grid of live metrics (bad values in the alert color) and the DNS
// provider as outlined segments. NetStats only measures while this is open.
Item {
    id: root

    required property string output
    property bool shown: false // set by the island while this panel is the stage

    implicitWidth: 480
    implicitHeight: col.implicitHeight

    Binding {
        when: root.shown
        target: NetStats
        property: "active"
        value: true
    }

    Column {
        id: col
        width: parent.width
        spacing: 14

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
                    radius: height / 2
                    color: speed.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                }
                Row {
                    id: speedRow
                    anchors.centerIn: parent
                    spacing: 7
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        code: 0xF04C5 // speedometer
                        font.pixelSize: 13
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: NetStats.speedBusy ? "Testing…" : NetStats.speedResult >= 0 ? NetStats.formatBits(NetStats.speedResult) : "Speed test"
                        font.family: Appearance.font.mono
                        font.pixelSize: Appearance.font.small
                    }
                }
            }
        }

        Rule { width: parent.width }

        Grid {
            columns: 2
            columnSpacing: 28
            rowSpacing: 7
            Datum { label: "Ping"; value: NetStats.ping >= 0 ? Math.round(NetStats.ping) + " ms" : "--"; warn: NetStats.ping > 100 }
            Datum { label: "Packet loss"; value: Math.round(NetStats.loss * 100) + "%"; warn: NetStats.loss > 0 }
            Datum { label: "Receiving"; value: NetStats.formatRate(NetStats.rxRate) }
            Datum { label: "Sending"; value: NetStats.formatRate(NetStats.txRate) }
            Datum { label: "Received"; value: NetStats.formatBytes(NetStats.rxTotal) }
            Datum { label: "Sent"; value: NetStats.formatBytes(NetStats.txTotal) }
            Datum { label: "Address"; value: NetStats.ip || "--" }
            Datum { label: "Gateway"; value: NetStats.gateway || "--" }
        }

        Rule { width: parent.width }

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

    component Datum: Row {
        property string label
        property string value
        property bool warn: false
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
            color: parent.warn ? Appearance.m3.error : Appearance.m3.surfaceFg
        }
    }
}
