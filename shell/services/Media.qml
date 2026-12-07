pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The MPRIS player the shell shows: the one playing, else one that is paused, else
// the first one.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    // A player picked with cycle() wins while it exists; otherwise the one playing.
    property var pinned: null
    readonly property var player: (pinned && players.includes(pinned)) ? pinned
        : players.find(p => p.isPlaying) ?? players.find(p => p.playbackState === MprisPlaybackState.Paused) ?? players[0] ?? null
    readonly property int index: players.indexOf(player)
    readonly property bool active: player !== null
    readonly property bool playing: player?.isPlaying ?? false
    // something to show: playing or paused (not stopped, not gone). The media pill
    // stays out while this holds.
    readonly property bool present: playing || player?.playbackState === MprisPlaybackState.Paused
    readonly property string title: player?.trackTitle || player?.identity || ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property real length: player?.length ?? 0
    readonly property real position: player?.position ?? 0
    readonly property real progress: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0

    function cycle() {
        if (players.length > 1)
            pinned = players[(index + 1) % players.length];
    }

    function seekTo(seconds) {
        if (player?.canSeek)
            player.position = Math.max(0, Math.min(length, seconds));
    }

    function toggle() {
        if (player?.canTogglePlaying)
            player.togglePlaying();
    }
    function next() {
        if (player?.canGoNext)
            player.next();
    }
    function previous() {
        if (player?.canGoPrevious)
            player.previous();
    }

    // seconds -> "3:07"
    function time(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // MPRIS doesn't push position updates; poll only while something plays.
    Timer {
        interval: 1000
        repeat: true
        running: root.playing
        onTriggered: root.player?.positionChanged()
    }
}
