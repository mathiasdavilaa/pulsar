pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    id: root

    // the Wi-Fi radio (NetworkManager), switchable
    readonly property bool wifiEnabled: Networking.wifiEnabled
    function setWifi(on) {
        Networking.wifiEnabled = on;
    }

    readonly property var devices: Networking.devices?.values ?? []
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifiDevice: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wifiNetwork: wifiDevice?.networks?.values?.find(n => n.connected) ?? null

    // "wired" | "wifi" | "none"
    readonly property string kind: wired ? "wired" : wifiNetwork ? "wifi" : "none"
    readonly property real signal: wifiNetwork?.signalStrength ?? 0
    readonly property string label: wired ? (wired.name ?? "") : (wifiNetwork?.name ?? "")

    readonly property int icon: kind === "wired" ? 0xF0200
        : kind === "none" ? 0xF05AA
        : signal > 0.75 ? 0xF0925
        : signal > 0.5 ? 0xF0922
        : signal > 0.25 ? 0xF091F
        : 0xF092F
}
