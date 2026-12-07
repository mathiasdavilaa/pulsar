pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property bool discovering: adapter?.discovering ?? false
    readonly property var devices: adapter?.devices?.values ?? []
    readonly property var connected: devices.filter(d => d.connected)
    // paired first (connected on top), then what discovery found
    readonly property var paired: devices.filter(d => d.paired || d.bonded)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    readonly property var nearby: devices.filter(d => !d.paired && !d.bonded && d.name)
    readonly property int stateIcon: !available || !enabled ? 0xF00B2 : connected.length > 0 ? 0xF00B1 : 0xF00AF

    function setEnabled(v) {
        if (adapter)
            adapter.enabled = v;
    }

    function setDiscovering(v) {
        if (adapter && adapter.enabled)
            adapter.discovering = v;
    }

    // freedesktop icon name -> Nerd Font glyph
    function icon(d) {
        const i = d?.icon ?? "";
        if (i.includes("headset") || i.includes("headphone") || i.includes("audio"))
            return 0xF02CB;
        if (i.includes("mouse"))
            return 0xF037D;
        if (i.includes("keyboard"))
            return 0xF030C;
        if (i.includes("phone"))
            return 0xF011C;
        if (i.includes("gaming") || i.includes("joystick"))
            return 0xF0EB5;
        return 0xF00AF; // bluetooth
    }
}
