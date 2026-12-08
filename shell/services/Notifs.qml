pragma Singleton

import QtQuick
import Quickshell
import qs.config
import Quickshell.Io
import Quickshell.Services.Notifications

// The shell is the desktop's notification server (nothing else was running).
// Keeps every notification until it's dismissed and announces new ones so the
// island can pop them up (not in focus mode, which doubles as Do Not Disturb).
//
// Survives restarts: each notification is also written as a plain record to
// Quickshell.statePath("notifications.json"). Live ones are shown as the real
// objects (actions work); after a restart their records come back as look-alike
// objects (no actions: the app that sent them isn't listening any more).
Singleton {
    id: root

    property var records: []   // [{ key, appName, appIcon, image, desktopEntry, summary, body, urgency, time }], oldest first
    property var keys: ({})    // live notification id → its record key
    property int unseen: 0     // arrived since the panel was last opened
    readonly property string session: String(Date.now())

    signal arrived(var notification)
    // an app replaced a notification in place (a progress, a download): the pop-up
    // showing it starts its clock again
    signal updated(var notification)

    // newest first: the live notifications, then the records left from before
    readonly property var list: {
        const live = server.trackedNotifications.values.slice().reverse();
        const used = new Set();
        for (const n of live) {
            const k = keyOf(n, used);
            if (k)
                used.add(k);
        }
        const old = records.filter(r => !used.has(r.key)).sort((a, b) => b.time - a.time).map(restored);
        return live.concat(old);
    }

    // a live notification's record: by id this session, else (after a hot reload
    // kept it alive) the record with the same content
    function keyOf(n, used) {
        return keys[n.id] ?? records.find(r => !(used?.has(r.key)) && r.appName === n.appName && r.summary === n.summary && r.body === n.body)?.key;
    }

    // the cards' ×: closes a live one and forgets its record either way
    function dismiss(n) {
        if (n.recordKey) {
            forget(n.recordKey);
            return;
        }
        const k = keyOf(n);
        n.dismiss();
        if (k)
            forget(k);
    }
    readonly property int count: list.length

    // the panel's groups: one per app, newest app first, its notifications newest
    // first ({ key, appName, items })
    readonly property var groups: {
        const out = [];
        const at = {};
        for (const n of list) {
            const key = String(n.desktopEntry || n.appName || "other").toLowerCase();
            if (at[key] === undefined) {
                at[key] = out.length;
                out.push({ key: key, appName: n.appName || "Other", items: [] });
            }
            out[at[key]].items.push(n);
        }
        return out;
    }
    function dismissGroup(g) {
        for (const n of g.items.slice())
            dismiss(n);
    }

    // a record dressed as a notification for the cards
    function restored(r) {
        return {
            id: r.key, recordKey: r.key, appName: r.appName, appIcon: r.appIcon, image: r.image,
            desktopEntry: r.desktopEntry, summary: r.summary, body: r.body, urgency: r.urgency,
            actions: [], time: r.time,
            dismiss: () => root.forget(r.key)
        };
    }

    function forget(key) {
        commit(records.filter(r => r.key !== key));
    }
    function clearAll() {
        for (const n of server.trackedNotifications.values.slice())
            n.dismiss();
        commit([]);
    }
    // "Keep for" in the settings: forget what's older (live ones are closed too)
    function prune() {
        if (Settings.notifKeepDays <= 0)
            return;
        const cutoff = Date.now() - Settings.notifKeepDays * 86400000;
        const old = new Set(records.filter(r => r.time < cutoff).map(r => r.key));
        if (old.size === 0)
            return;
        for (const n of server.trackedNotifications.values.slice())
            if (old.has(keyOf(n)))
                n.dismiss();
        commit(records.filter(r => !old.has(r.key)));
    }
    Timer {
        interval: 3600000
        repeat: true
        running: Settings.notifKeepDays > 0
        onRunningChanged: if (running) root.prune()
        onTriggered: root.prune()
    }

    function markSeen() {
        unseen = 0;
        saved.unseen = 0;
    }

    function commit(list) {
        // records leaving the list (dismissed, cleared, too old, past 200) take their
        // picture copies with them
        const kept = new Set(list.map(r => r.key));
        for (const r of records)
            if (!kept.has(r.key))
                dropPicture(r);
        records = list;
        saved.records = list;
    }

    // "now", "5m", "2h", "3d"
    function ago(n, now) {
        const t = n.time ?? records.find(r => r.key === keyOf(n))?.time;
        if (!t)
            return "";
        const s = Math.max(0, (now - t) / 1000);
        return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + "m" : s < 86400 ? Math.floor(s / 3600) + "h" : Math.floor(s / 86400) + "d";
    }

    // a live notification changed (or came again): its record follows, and the
    // island hears of it
    function refresh(n) {
        const k = keyOf(n);
        if (k)
            commit(records.map(r => r.key === k ? Object.assign({}, r, { summary: n.summary, body: n.body, urgency: n.urgency }) : r));
        updated(n);
    }

    // ---- what a card shows (NotifCard) ----
    // the sender's picture (a contact, a site): the notification's image
    // (or a file as its "app icon": some apps put the sender's picture there, ZapZap's
    // contact photos, niri's screenshot; a real app icon is a name from the theme)
    function photo(n) {
        if (n.image)
            return String(n.image);
        return isFile(n.appIcon) ? fileUrl(n.appIcon) : "";
    }
    function isFile(s) {
        return /^(\/|file:\/\/)/.test(String(s ?? ""));
    }
    function fileUrl(s) {
        s = String(s ?? "");
        return s.startsWith("file://") ? s : "file://" + s.split("/").map(encodeURIComponent).join("/");
    }
    // the app's mark: for a browser's notification, the site's icon when the icon
    // set has one (the site comes as the body's first line, "web.whatsapp.com"),
    // else the app's own icon, else its desktop entry's. Never a file: that's the
    // sender's picture (see photo), and the corner mark showed it a second time.
    readonly property var browsers: ["firefox", "zen", "zen-beta", "chromium", "google-chrome", "brave", "vivaldi", "librewolf", "floorp"]
    function appIcon(n) {
        Apps.revision; // (looked up again once the desktop entries have loaded)
        const site = siteIcon(n);
        if (site)
            return site;
        if (n.appIcon && !isFile(n.appIcon))
            return Apps.iconSource(n.appIcon);
        const e = n.desktopEntry ? DesktopEntries.byId(n.desktopEntry) : DesktopEntries.heuristicLookup(n.appName ?? "");
        return e ? Apps.iconSource(e.icon) : "";
    }
    function siteIcon(n) {
        const app = String(n.desktopEntry || n.appName || "").toLowerCase();
        if (!browsers.some(b => app.includes(b)))
            return "";
        const first = String(n.body ?? "").replace(/<[^>]*>/g, "").split("\n")[0].trim().toLowerCase();
        if (!/^[a-z0-9-]+(\.[a-z0-9-]+)+$/.test(first))
            return "";
        const labels = first.split(".");
        const names = [first, labels.slice(-2).join("."), labels[labels.length - 2]];
        for (const name of names) {
            const p = Quickshell.iconPath(name, true);
            if (p)
                return p;
        }
        return "";
    }
    // the "default" action is what clicking the notification does, not a button
    function defaultAction(n) {
        return (n.actions ?? []).find(a => a.identifier === "default") ?? null;
    }
    function buttons(n) {
        return (n.actions ?? []).filter(a => a.identifier !== "default");
    }
    // a click on the notification: its default action, if it has one (the app
    // takes you to what it was about); returns whether there was one
    function activate(n) {
        const a = defaultAction(n);
        if (!a)
            return false;
        a.invoke();
        return true;
    }

    // ---- pictures for the history ----
    // A sender may hand its picture in as a file it deletes soon after (browsers
    // write one per notification into a temporary folder). The live card draws it at
    // once, but the record must outlive it: so the record keeps its own copy, made
    // as the notification arrives, under the state folder; forgetting the record
    // deletes the copy.
    readonly property string pictureDir: Quickshell.statePath("notification-pictures")
    function keepPicture(src, key) {
        let path = String(src ?? "");
        if (path.startsWith("file://"))
            path = decodeURIComponent(path.slice(7));
        if (!path.startsWith("/"))
            return ""; // pixels in a hint (image://) can't outlive the notification
        const ext = (path.match(/\.(png|jpe?g|webp|gif|svg|bmp)$/i) ?? [".png"])[0];
        const dest = pictureDir + "/" + key + ext;
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\" && cp -f -- \"$2\" \"$3\"", "sh", pictureDir, path, dest]);
        return "file://" + dest;
    }
    function dropPicture(r) {
        const p = String(r?.image ?? "");
        if (p.startsWith("file://" + pictureDir))
            Quickshell.execDetached(["rm", "-f", "--", decodeURIComponent(p.slice(7))]);
    }

    // an image for a notification: its own image, else its app icon, else the
    // desktop entry's icon
    function icon(n) {
        if (n.image)
            return n.image;
        if (n.appIcon)
            return Apps.iconSource(n.appIcon);
        const e = n.desktopEntry ? DesktopEntries.byId(n.desktopEntry) : null;
        return e ? Apps.iconSource(e.icon) : "";
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: n => {
            // Claude Code's own notifications ("Claude is waiting for your input", sent
            // through the terminal, so they come as kitty's, titled "Claude Code") are
            // dropped: the agent pill and the island already say what matters
            if (n.summary === "Claude Code")
                return;
            // the same notification again (an app replacing it): update, don't add
            if (root.keys[n.id] && root.records.some(r => r.key === root.keys[n.id])) {
                root.refresh(n);
                return;
            }
            n.tracked = true;
            const key = root.session + "-" + n.id;
            const k = Object.assign({}, root.keys);
            k[n.id] = key;
            root.keys = k;
            // the record keeps its own copy of a file picture (see keepPicture)
            const img = root.keepPicture(n.image || (root.isFile(n.appIcon) ? n.appIcon : ""), key);
            root.commit(root.records.concat([{
                key: key, appName: n.appName, appIcon: n.appIcon, desktopEntry: n.desktopEntry,
                image: img,
                summary: n.summary, body: n.body, urgency: n.urgency, time: Date.now()
            }]).slice(-200));
            n.summaryChanged.connect(() => root.refresh(n));
            n.bodyChanged.connect(() => root.refresh(n));
            // gone for good when dismissed or closed by its app; not when it merely expires
            n.closed.connect(reason => {
                if (reason !== NotificationCloseReason.Expired)
                    root.forget(key);
            });
            root.unseen++;
            saved.unseen = root.unseen;
            // a subtle, muffled two-tap (assets/notify.wav; assets/chime.pl notify),
            // not in focus mode, not for low-urgency ones, and not for the shell's own
            // (the timer and reminders bring their own chime)
            const held = ShellState.focus && Settings.focusHoldsNotifications && !(Settings.criticalBreaksFocus && n.urgency === NotificationUrgency.Critical);
            if (Settings.soundNotify && !held && n.urgency !== NotificationUrgency.Low && n.appName !== "Shell")
                Quickshell.execDetached(["pw-play", Quickshell.shellPath("assets/notify.wav")]);
            root.arrived(n);
        }
    }

    FileView {
        id: file
        path: Quickshell.statePath("notifications.json")
        watchChanges: false
        printErrors: false
        property bool ready: false
        // only after the first load, so the adapter's defaults never overwrite it
        onAdapterUpdated: if (ready) writeAdapter()
        onLoaded: {
            root.records = saved.records ?? [];
            root.unseen = saved.unseen ?? 0;
            ready = true;
            root.prune();
        }
        onLoadFailed: err => {
            ready = true;
            if (err === FileViewError.FileNotFound) {
                saved.records = root.records;
                writeAdapter();
            }
        }

        JsonAdapter {
            id: saved
            property var records: []
            property int unseen: 0
        }
    }
}
