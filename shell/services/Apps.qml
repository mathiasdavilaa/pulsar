pragma Singleton

import QtQuick
import Quickshell

// App metadata from desktop entries (icons and names for niri app_ids).
Singleton {
    // Bump bindings once desktop entries finish loading (they load asynchronously).
    readonly property int revision: DesktopEntries.applications.values.length

    function entry(appId) {
        if (!appId)
            return null;
        return DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId);
    }

    // an icon name or path as an image source: absolute paths (some desktop entries,
    // e.g. kitty's, point at a .png) become file:// URLs, names go through the theme
    function iconSource(name) {
        if (!name)
            return "";
        if (name.startsWith("/"))
            return "file://" + name;
        return name.includes("://") ? name : Quickshell.iconPath(name, true);
    }

    function icon(appId) {
        const e = entry(appId);
        return iconSource(e?.icon ?? appId)
            || Quickshell.iconPath(appId, true)
            || Quickshell.iconPath("application-x-executable", true);
    }

    // the desktop entry for a program known only by a loose name (a PipeWire stream's
    // application.name or binary: "zen" for zen-beta.desktop): the id itself, else an
    // entry whose id, name or startup class starts with it; null if none
    function guess(name) {
        const n = String(name ?? "").toLowerCase();
        if (!n)
            return null;
        const direct = DesktopEntries.byId(n);
        if (direct)
            return direct;
        const all = DesktopEntries.applications.values;
        return all.find(e => (e.id ?? "").toLowerCase().startsWith(n) || (e.startupClass ?? "").toLowerCase() === n)
            ?? all.find(e => (e.name ?? "").toLowerCase().startsWith(n))
            ?? null;
    }

    function name(appId) {
        return entry(appId)?.name ?? appId ?? "";
    }
}
