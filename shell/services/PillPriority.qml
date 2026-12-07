pragma Singleton

import QtQuick
import Quickshell
import qs.config

// How important each satellite pill is right now, so a more important one can take
// the place of a less important one (Island gives the slots to the top scores).
// A score is the sum of criteria, each with its weight:
//   in use      1000  its panel is open from it (it must stay: always wins)
//   needs you    100  it waits on you (an agent's permission request)
//   urgency    0–40   time is running out (a countdown's last minute, rising)
//   activity  40 / 10 live (playing, counting, working) / idle (paused)
//   freshness  0–30   something just happened (started, a new track, a finished
//                     turn), fading over 10 s
//   preference ±20    the user's Low / Normal / High for that pill (settings)
//   stability     8   already on screen, so near-equal pills don't swap back
//                     and forth
// `evaluate()` returns the score with its reasons (`pulsar call pills` lists them).
Singleton {
    id: root

    readonly property var weights: ({
            inUse: 1000,
            needsYou: 100,
            urgency: 40,
            live: 40,
            idle: 10,
            freshness: 30,
            preference: 20,
            stability: 8
        })
    readonly property real freshFor: 10000 // ms

    // ---- freshness: when each pill last had news ----
    property var newsAt: ({ media: 0, timer: 0, agent: 0 })
    // what the shell restores as it starts (a session still working, a paused timer)
    // is not news
    property bool started: false
    Timer {
        interval: 3000
        running: true
        onTriggered: root.started = true
    }
    function news(key) {
        if (!started)
            return;
        const n = Object.assign({}, newsAt);
        n[key] = Date.now();
        newsAt = n;
        now = Date.now();
    }
    Connections {
        target: Media
        function onPlayingChanged() { if (Media.playing) root.news("media"); }
        function onTitleChanged() { if (Media.playing) root.news("media"); }
    }
    Connections {
        target: Timers
        function onRunningChanged() { if (Timers.running) root.news("timer"); }
        function onSwRunningChanged() { if (Timers.swRunning) root.news("timer"); }
    }
    Connections {
        target: Agents
        function onWorkingChanged() { if (Agents.working) root.news("agent"); }
        function onFinishedChanged() { if (Agents.finished) root.news("agent"); }
    }

    // the clock behind freshness and urgency: ticks only while one of them moves
    property real now: Date.now()
    readonly property bool ticking: Object.keys(newsAt).some(k => now - newsAt[k] < freshFor)
        || (Timers.running && Timers.remaining < 60000)
    Timer {
        interval: 500
        repeat: true
        running: root.ticking
        onTriggered: root.now = Date.now()
    }

    function preferenceOf(key) {
        return key === "media" ? Settings.pillPrioMedia : key === "timer" ? Settings.pillPrioTimer : Settings.pillPrioAgent;
    }

    // a pill's score and why; `ctx`: { open, shown } from the island
    function evaluate(key, ctx) {
        const w = weights, reasons = [];
        let s = 0;
        const add = (points, why) => {
            if (points !== 0) {
                s += points;
                reasons.push((points > 0 ? "+" : "") + Math.round(points) + " " + why);
            }
        };
        if (ctx.open)
            add(w.inUse, "in use");
        if (key === "media") {
            add(Media.playing ? w.live : w.idle, Media.playing ? "playing" : "paused");
        } else if (key === "timer") {
            const live = Timers.running || Timers.swRunning;
            add(live ? w.live : w.idle, live ? "counting" : "paused");
            if (Timers.running && Timers.remaining < 60000)
                add(w.urgency * (1 - Timers.remaining / 60000), "last minute");
        } else if (key === "agent") {
            if (Agents.pending.length > 0)
                add(w.needsYou, "needs you");
            add(Agents.working ? w.live : w.idle, Agents.working ? "working" : "done");
            if (Agents.finished?.error)
                add(w.urgency / 2, "failed");
        }
        const age = now - (newsAt[key] ?? 0);
        if (age < freshFor)
            add(w.freshness * (1 - age / freshFor), "just happened");
        add(w.preference * preferenceOf(key), "your preference");
        if (ctx.shown)
            add(w.stability, "on screen");
        return { key: key, score: s, reasons: reasons };
    }
    function score(key, ctx) {
        return evaluate(key, ctx).score;
    }
}
