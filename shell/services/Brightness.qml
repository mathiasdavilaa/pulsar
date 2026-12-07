pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen brightness for external monitors, over DDC/CI (ddcutil, VCP feature 0x10).
// Needs the i2c-dev kernel module and access to /dev/i2c-* (the NixOS module's
// `programs.pulsar.ddc` sets both up). DDC is slow (a tenth of a second or more per
// call), so requests queue: one ddcutil runs at a time, and presses that arrive
// meanwhile add up into one change per monitor.
//   change(output, how): how = "up" | "down" (5 %), "+N" | "-N", or "N" (0–100)
// Monitors are matched to niri's output names through the DRM connector ddcutil
// reports (card1-DP-3 → DP-3); found on the first request.
Singleton {
    id: root

    property var displays: ({})   // output -> { bus, value, max } (value -1 until read)
    property bool detected: false
    property string lastError: ""
    property var requests: ({})   // output -> { abs } or { delta }, waiting for ddcutil

    function percentOf(d) {
        return d && d.value >= 0 && d.max > 0 ? Math.round(d.value / d.max * 100) : -1;
    }

    // Returns what it can say right away (the level it's heading to, when known).
    function change(output, how) {
        const a = (how ?? "").trim();
        let req;
        if (a === "up" || a === "down")
            req = { delta: a === "up" ? 5 : -5 };
        else if (/^[+-]\d+$/.test(a))
            req = { delta: Number(a) };
        else if (/^\d+$/.test(a))
            req = { abs: Math.min(100, Number(a)) };
        else if (a !== "")
            return "usage: brightness [up | down | +N | -N | 0-100]";

        if (detected && !displays[output])
            return lastError || output + ": no DDC/CI monitor (is DDC/CI on in its menu?)";

        if (req) {
            const all = Object.assign({}, requests);
            const prev = all[output];
            if (prev && req.delta !== undefined)
                all[output] = prev.abs !== undefined ? { abs: prev.abs + req.delta } : { delta: prev.delta + req.delta };
            else
                all[output] = req;
            requests = all;
            pump();
        } else {
            // only asked: say it, or read it first
            const p = percentOf(displays[output]);
            if (p >= 0)
                return output + ": " + p + "%";
            requests = Object.assign({}, requests, { [output]: { delta: 0 } });
            pump();
        }

        const d = displays[output];
        const r = requests[output];
        if (d && d.value >= 0 && r) {
            const to = r.abs !== undefined ? r.abs : percentOf(d) + r.delta;
            return output + ": " + Math.max(0, Math.min(100, to)) + "%";
        }
        return lastError || output + ": working…";
    }

    // runs the next ddcutil call, if none is running
    function pump() {
        if (proc.running)
            return;
        if (!detected) {
            run("detect", ["ddcutil", "detect", "--brief"]);
            return;
        }
        for (const output of Object.keys(requests)) {
            const d = displays[output];
            if (!d) {
                drop(output);
                continue;
            }
            if (d.value < 0) {
                run("get:" + output, ["ddcutil", "--bus", String(d.bus), "getvcp", "10", "--brief"]);
                return;
            }
            const r = requests[output];
            drop(output);
            const pct = Math.max(0, Math.min(100, r.abs !== undefined ? r.abs : percentOf(d) + r.delta));
            const raw = Math.round(pct / 100 * d.max);
            if (raw === d.value)
                continue;
            displays = Object.assign({}, displays, { [output]: { bus: d.bus, max: d.max, value: raw } });
            run("set:" + output, ["ddcutil", "--bus", String(d.bus), "setvcp", "10", String(raw), "--noverify"]);
            return;
        }
    }

    function drop(output) {
        const all = Object.assign({}, requests);
        delete all[output];
        requests = all;
    }

    function run(job, command) {
        proc.job = job;
        proc.command = command;
        proc.running = true;
    }

    Process {
        id: proc
        property string job
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: code => {
            const text = out.text;
            if (job === "detect") {
                root.detected = true;
                const found = {};
                // "Display N" blocks: "I2C bus: /dev/i2c-6", "DRM connector: card1-DP-3"
                for (const block of text.split(/\n(?=Display \d)/)) {
                    if (!/^Display \d/.test(block))
                        continue;
                    const bus = block.match(/I2C bus:\s*\/dev\/i2c-(\d+)/);
                    const conn = block.match(/DRM[_ ]connector:\s*(\S+)/);
                    if (bus && conn)
                        found[conn[1].replace(/^card\d+-/, "")] = { bus: Number(bus[1]), value: -1, max: 100 };
                }
                root.displays = found;
                if (code !== 0 || Object.keys(found).length === 0)
                    root.lastError = (err.text + text).includes("i2c-dev") || (err.text + text).includes("No /dev/i2c")
                        ? "no I2C access: turn on programs.pulsar.ddc (or load i2c-dev)"
                        : code !== 0 ? "ddcutil failed: " + (err.text.trim().split("\n")[0] || "exit " + code)
                        : "no DDC/CI monitor found";
            } else if (job.startsWith("get:")) {
                const output = job.slice(4);
                const m = text.match(/VCP 10 C (\d+) (\d+)/);
                const d = root.displays[output];
                if (m && d) {
                    root.displays = Object.assign({}, root.displays, { [output]: { bus: d.bus, value: Number(m[1]), max: Number(m[2]) || 100 } });
                    root.lastError = "";
                } else {
                    // no brightness to read on this one: forget it
                    const all = Object.assign({}, root.displays);
                    delete all[output];
                    root.displays = all;
                    root.lastError = output + ": the monitor didn't report its brightness";
                }
            } else if (job.startsWith("set:") && code !== 0) {
                const output = job.slice(4);
                const d = root.displays[output];
                if (d) // read it again next time
                    root.displays = Object.assign({}, root.displays, { [output]: { bus: d.bus, value: -1, max: d.max } });
                root.lastError = output + ": ddcutil couldn't set the brightness";
            }
            root.pump();
        }
    }
}
