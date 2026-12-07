pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The session: the screensaver, the lock screen (services/Lock.qml), and leaving it:
// suspend (locks first), log out (quits niri), reboot, shut down. Used by the session
// panel and by `pulsar call <action>`.
Singleton {
    id: root

    // the screensaver is up on every monitor (island/Screensaver.qml); any input ends it
    property bool screensaver: false

    function lock() {
        Lock.lock();
    }

    function suspend() {
        Lock.lock(); // wake up to the lock screen
        run(["systemctl", "suspend"]);
    }

    function logout() {
        Niri.action("Quit", { skip_confirmation: true });
    }

    function reboot() {
        run(["systemctl", "reboot"]);
    }

    function shutdown() {
        run(["systemctl", "poweroff"]);
    }

    function run(command) {
        Quickshell.execDetached(command);
    }

    // how long the machine has been up, "3 h 12 min" (read when asked)
    function uptime() {
        uptimeFile.reload();
        const s = Math.floor(Number(uptimeFile.text().split(" ")[0]) || 0);
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return d > 0 ? d + " d " + h + " h" : h > 0 ? h + " h " + m + " min" : m + " min";
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        blockLoading: true
        printErrors: false
    }
}
