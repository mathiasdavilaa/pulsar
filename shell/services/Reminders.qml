pragma Singleton

import QtQuick
import Quickshell
import qs.config
import Quickshell.Io

// Reminders, per day, saved in Quickshell.statePath("reminders.json").
// A reminder: { id, date: "YYYY-MM-DD", time: "HH:mm" or "", text, done, notified }.
// Timed ones raise a notification (with their own chime, assets/reminder.wav) when due.
Singleton {
    id: root

    // the list itself; every change is mirrored into the JSON file
    property var items: []
    function commit(list) {
        items = list;
        store.items = list;
    }
    function nextId() {
        return items.reduce((m, r) => Math.max(m, r.id), 0) + 1;
    }
    // the day the reminders panel shows; the calendar sets it when a day is clicked
    property date selected: new Date()

    // "YYYY-MM-DD" for a Date (local time)
    function key(d) {
        return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
    }
    // a day's reminders: timed first, by time, then the rest in the order added
    function on(d) {
        const k = key(d);
        return items.filter(r => r.date === k).sort((a, b) =>
            (a.time === "") - (b.time === "") || a.time.localeCompare(b.time) || a.id - b.id);
    }
    // anything still pending that day (for the calendar's dot)
    function pendingOn(d) {
        const k = key(d);
        return items.some(r => r.date === k && !r.done);
    }

    function add(d, text, time) {
        text = String(text).trim();
        if (!text)
            return;
        commit(items.concat([{ id: nextId(), date: key(d), time: time ?? "", text: text, done: false, notified: false }]));
    }
    function toggle(id) {
        commit(items.map(r => r.id === id ? Object.assign({}, r, { done: !r.done }) : r));
    }
    function remove(id) {
        commit(items.filter(r => r.id !== id));
    }

    // a time field shaped into HH:mm while typing: digits only, the colon placed after
    // the hour, a leading 0 when the first digit can't start an hour (9 → 09), and
    // digits that would make an impossible time refused
    function shapeTime(text) {
        let d = String(text).replace(/\D/g, "").slice(0, 4);
        if (d.length >= 1 && d[0] > "2")
            d = ("0" + d).slice(0, 4);
        if (d.length >= 2 && Number(d.slice(0, 2)) > 23)
            d = d.slice(0, 1);
        if (d.length >= 3 && d[2] > "5")
            d = d.slice(0, 2);
        return d.length > 2 ? d.slice(0, 2) + ":" + d.slice(2) : d;
    }
    // "930" / "9:30" / "09:30" → "09:30"; "" stays ""; anything else → null
    function normTime(t) {
        t = String(t).trim();
        if (t === "")
            return "";
        const m = t.match(/^(\d{1,2}):?(\d{2})$/) || t.match(/^(\d{1,2})$/);
        if (!m)
            return null;
        const h = Number(m[1]), mi = Number(m[2] ?? 0);
        if (h > 23 || mi > 59)
            return null;
        return String(h).padStart(2, "0") + ":" + String(mi).padStart(2, "0");
    }

    // check timed reminders twice a minute; only while some are waiting
    Timer {
        interval: 30000
        repeat: true
        triggeredOnStart: true
        running: root.items.some(r => r.time !== "" && !r.done && !r.notified)
        onTriggered: {
            const now = new Date();
            const today = root.key(now);
            const hm = String(now.getHours()).padStart(2, "0") + ":" + String(now.getMinutes()).padStart(2, "0");
            const due = root.items.filter(r => r.time !== "" && !r.done && !r.notified && (r.date < today || (r.date === today && r.time <= hm)));
            if (due.length === 0)
                return;
            root.commit(root.items.map(r => due.some(d => d.id === r.id) ? Object.assign({}, r, { notified: true }) : r));
            for (const r of due) {
                const p = notify.createObject(root, { command: ["sh", "-c", "notify-send -a Shell -i appointment-soon \"$1\" \"$2\"; [ -n \"$3\" ] && pw-play \"$3\"", "sh", "Reminder · " + r.time, r.text, Settings.soundReminder ? Quickshell.shellPath("assets/reminder.wav") : ""] });
                p.exited.connect(() => p.destroy());
                p.running = true;
            }
        }
    }
    Component {
        id: notify
        Process {}
    }

    FileView {
        path: Quickshell.statePath("reminders.json")
        watchChanges: false
        printErrors: false
        onAdapterUpdated: writeAdapter()
        onLoaded: root.items = store.items ?? []
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: store
            property var items: []
        }
    }
}
