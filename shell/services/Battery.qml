pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Laptop battery plus every other battery UPower knows (mice, headsets, ...).
Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool present: device?.isLaptopBattery ?? false
    readonly property real percentage: device?.percentage ?? 0 // 0..1
    readonly property bool charging: device?.state === UPowerDeviceState.Charging
        || device?.state === UPowerDeviceState.FullyCharged

    // Peripheral batteries (not the laptop one, not line power).
    readonly property var peripherals: (UPower.devices?.values ?? []).filter(d =>
        d.ready && d.isPresent && !d.isLaptopBattery
        && d.type !== UPowerDeviceType.LinePower && d.type !== UPowerDeviceType.Battery)

    readonly property bool any: present || peripherals.length > 0
    // What the bar ring shows: the laptop, else the emptiest peripheral.
    readonly property real ringValue: present ? percentage
        : peripherals.length ? Math.min(...peripherals.map(d => d.percentage)) : 0

    function deviceName(d) {
        if (d.model)
            return d.model;
        const names = {
            [UPowerDeviceType.Mouse]: "Mouse",
            [UPowerDeviceType.Keyboard]: "Keyboard",
            [UPowerDeviceType.Headset]: "Headset",
            [UPowerDeviceType.Headphones]: "Headphones",
            [UPowerDeviceType.GamingInput]: "Controller",
            [UPowerDeviceType.Phone]: "Phone",
            [UPowerDeviceType.Tablet]: "Tablet",
            [UPowerDeviceType.Pen]: "Pen",
            [UPowerDeviceType.Touchpad]: "Touchpad"
        };
        return names[d.type] ?? "Device";
    }

    function deviceIcon(d) {
        switch (d.type) {
        case UPowerDeviceType.Mouse: return 0xF037D;        // mouse
        case UPowerDeviceType.Keyboard: return 0xF030C;     // keyboard
        case UPowerDeviceType.Headset:
        case UPowerDeviceType.Headphones: return 0xF02CB;   // headphones
        case UPowerDeviceType.GamingInput: return 0xF0EB5;  // controller
        case UPowerDeviceType.Phone: return 0xF011C;        // cellphone
        default: return 0xF0079;                            // battery
        }
    }

    // seconds -> "1h 47m"
    function duration(s) {
        if (!s || s <= 0)
            return "--";
        const h = Math.floor(s / 3600);
        const m = Math.round((s % 3600) / 60);
        return h > 0 ? h + "h " + m + "m" : m + "m";
    }
}
