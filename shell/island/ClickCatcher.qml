import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// "A click outside closes it", for the panels opened from a pill (ShellState.pinned).
// On Wayland the shell never hears clicks that land on other windows, so each
// screen gets this: a transparent full-screen layer under the island. It is always
// mapped (created before the islands, so it stays beneath them) and takes no input
// at all until a pinned panel is open; then its mask covers the screen, and any
// press that misses the island lands here and closes the panel. That press is
// used up, as with any popup.
PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property bool armed: ShellState.pinned && ShellState.expanded !== ""

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "shell-click-catcher"
    // over fullscreen apps while armed, like the open island above it (made first, it
    // stays beneath the island in the same layer)
    WlrLayershell.layer: root.armed ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // nothing takes input while unarmed (an empty region)
    mask: Region {
        item: root.armed ? catcher : null
    }

    MouseArea {
        id: catcher
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: ShellState.collapse()
    }
}
