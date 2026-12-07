pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Live network metrics for the network panel. Everything here only runs while
// `active` is true (the panel is open), so the shell costs nothing at rest.
Singleton {
    id: root

    property bool active: false

    // route
    property string dev: ""
    property string ip: ""
    property string gateway: ""
    property string connectionUuid: ""
    property string connectionName: ""

    // traffic
    property real rxRate: 0   // bytes/s
    property real txRate: 0
    property real rxTotal: 0  // bytes since boot
    property real txTotal: 0
    property real _lastRx: -1
    property real _lastTx: -1
    property real _lastTime: 0

    // latency
    property real ping: -1    // ms, -1 = unknown/timeout
    property var _samples: [] // true = reply, false = lost (last 20)
    readonly property real loss: _samples.length ? _samples.filter(s => !s).length / _samples.length : 0

    // DNS: "dhcp" | "cloudflare" | "google" | "custom"
    property string dnsMode: ""
    property string dnsServers: ""
    property bool dnsBusy: false
    property string dnsError: ""
    readonly property var dnsPresets: ({
            cloudflare: "1.1.1.1 1.0.0.1",
            google: "8.8.8.8 8.8.4.4"
        })

    // speed test (download only, from Cloudflare's speed endpoint)
    property bool speedBusy: false
    property real speedResult: -1 // bits/s

    onActiveChanged: {
        if (active) {
            _samples = [];
            ping = -1;
            _lastRx = -1;
            refresh();
        }
    }

    function refresh() {
        route.running = true;
        traffic.running = true;
    }

    function formatBytes(b) {
        if (b < 1000)
            return Math.round(b) + " B";
        const units = ["KB", "MB", "GB", "TB"];
        let i = -1;
        do {
            b /= 1000;
            i++;
        } while (b >= 1000 && i < units.length - 1);
        return b.toFixed(i >= 2 ? 2 : 1) + " " + units[i];
    }

    function formatRate(b) {
        return formatBytes(b) + "/s";
    }

    function formatBits(bits) {
        return bits >= 1e9 ? (bits / 1e9).toFixed(2) + " Gb/s" : (bits / 1e6).toFixed(1) + " Mb/s";
    }

    // ---- DNS ----
    function setDns(mode, custom) {
        if (!connectionUuid || !dev || dnsBusy)
            return;
        let servers = "";
        let ignore = "yes";
        if (mode === "dhcp")
            ignore = "no";
        else if (mode === "custom")
            servers = (custom ?? "").trim().split(/[\s,]+/).filter(s => s).join(",");
        else
            servers = dnsPresets[mode].split(" ").join(",");
        if (mode === "custom" && !servers) {
            dnsError = "Enter at least one DNS server";
            return;
        }
        dnsError = "";
        dnsBusy = true;
        // reapply changes DNS without taking the link down
        dnsSet.command = ["sh", "-c", 'nmcli connection modify "$1" ipv4.ignore-auto-dns "$2" ipv4.dns "$3" ipv6.ignore-auto-dns "$2" && nmcli device reapply "$4"', "sh", connectionUuid, ignore, servers, dev];
        dnsSet.running = true;
    }

    function startSpeedTest() {
        if (speedBusy)
            return;
        speedBusy = true;
        speedResult = -1;
        speed.running = true;
    }

    // `ip route get` tells which interface, address and gateway reach the internet.
    Process {
        id: route
        command: ["ip", "-j", "route", "get", "1.1.1.1"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text)[0] ?? {};
                    root.dev = r.dev ?? "";
                    root.ip = r.prefsrc ?? "";
                    root.gateway = r.gateway ?? "";
                } catch (e) {
                    root.dev = root.ip = root.gateway = "";
                }
                if (root.dev)
                    conn.running = true;
            }
        }
    }

    // active connection on that device, then its DNS settings
    Process {
        id: conn
        command: ["nmcli", "-g", "GENERAL.CON-UUID,GENERAL.CONNECTION", "device", "show", root.dev]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.connectionUuid = (lines[0] ?? "").trim();
                root.connectionName = (lines[1] ?? "").trim();
                if (root.connectionUuid)
                    dnsGet.running = true;
            }
        }
    }

    Process {
        id: dnsGet
        command: ["nmcli", "-g", "ipv4.ignore-auto-dns,ipv4.dns", "connection", "show", root.connectionUuid]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                const ignore = (lines[0] ?? "").trim() === "yes";
                const servers = (lines[1] ?? "").trim().split(",").map(s => s.trim()).filter(s => s).join(" ");
                root.dnsServers = servers;
                if (!ignore)
                    root.dnsMode = "dhcp";
                else if (servers === root.dnsPresets.cloudflare)
                    root.dnsMode = "cloudflare";
                else if (servers === root.dnsPresets.google)
                    root.dnsMode = "google";
                else
                    root.dnsMode = "custom";
            }
        }
    }

    Process {
        id: dnsSet
        stderr: StdioCollector {
            id: dnsErr
        }
        onExited: code => {
            root.dnsBusy = false;
            if (code !== 0)
                root.dnsError = dnsErr.text.trim().split("\n").pop() || "nmcli failed";
            dnsGet.running = true;
        }
    }

    // byte counters for every interface
    Process {
        id: traffic
        command: ["cat", "/proc/net/dev"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.dev)
                    return;
                const line = text.split("\n").find(l => l.trim().startsWith(root.dev + ":"));
                if (!line)
                    return;
                const f = line.split(":")[1].trim().split(/\s+/);
                const rx = Number(f[0]);
                const tx = Number(f[8]);
                const now = Date.now();
                if (root._lastRx >= 0) {
                    const dt = (now - root._lastTime) / 1000;
                    if (dt > 0) {
                        root.rxRate = Math.max(0, (rx - root._lastRx) / dt);
                        root.txRate = Math.max(0, (tx - root._lastTx) / dt);
                    }
                }
                root._lastRx = rx;
                root._lastTx = tx;
                root._lastTime = now;
                root.rxTotal = rx;
                root.txTotal = tx;
            }
        }
    }

    Process {
        id: pinger
        command: ["ping", "-n", "-c", "1", "-W", "1", "1.1.1.1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/time=([\d.]+)/);
                root.ping = m ? Number(m[1]) : -1;
                const s = root._samples.concat([!!m]);
                root._samples = s.slice(-20);
            }
        }
    }

    Process {
        id: speed
        command: ["curl", "-s", "-o", "/dev/null", "--max-time", "12", "-w", "%{speed_download}", "https://speed.cloudflare.com/__down?bytes=25000000"]
        stdout: StdioCollector {
            onStreamFinished: {
                const bytesPerSec = Number(text.trim());
                root.speedResult = bytesPerSec > 0 ? bytesPerSec * 8 : 0;
                root.speedBusy = false;
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        onTriggered: traffic.running = true
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.active
        triggeredOnStart: true
        onTriggered: if (!pinger.running) pinger.running = true
    }

    Timer {
        interval: 10000
        repeat: true
        running: root.active
        onTriggered: route.running = true
    }
}
