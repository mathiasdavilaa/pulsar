import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Switching to a workspace that has a name (Settings → Workspaces) shows that name
// for a second in a small notch rising from the bottom edge: the top notch's shape
// turned upside down. It reserves no space and takes no input.
// (A trial: the look may become a pill; the trigger and the names stay.)
PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property var active: Niri.activeWorkspaceOn(modelData.name)
    property var lastId: null
    property string label: ""
    property bool shown: false

    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: Appearance.island.compactH + 12
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "shell-workspace-name"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    // mapped only while it shows or folds away
    visible: shown || surface._h > 0.5

    onActiveChanged: {
        const id = active?.id ?? null;
        if (id === null || id === lastId)
            return;
        const first = lastId === null; // the shell starting, not a switch
        lastId = id;
        if (first)
            return;
        const name = Settings.workspaceName(active);
        if (name === "") {
            shown = false;
            return;
        }
        show(name);
    }

    function show(name) {
        label = name;
        shown = true;
        hold.restart();
    }

    Timer {
        id: hold
        interval: 1000
        onTriggered: root.shown = false
    }

    // the island's Surface, upside down: its "top" edge is the screen's bottom
    Item {
        anchors.fill: parent
        rotation: 180

        Surface {
            id: surface
            anchors.fill: parent
            color: Appearance.m3.surfaceContainerLowest
            bodyWidth: root.shown ? text.implicitWidth + 2 * Appearance.island.pad + 8 : 60
            bodyHeight: root.shown ? Appearance.island.compactH : 0
            topCorner: -Appearance.bar.flare
            bottomCorner: Appearance.island.compactRadius
        }
    }

    // the body, in the window's own (upright) coordinates
    Item {
        x: (root.width - surface._w) / 2
        y: root.height - surface._h
        width: surface._w
        height: surface._h
        clip: true

        StyledText {
            id: text
            anchors.horizontalCenter: parent.horizontalCenter
            y: (Appearance.island.compactH - height) / 2
            text: root.label
            font.pixelSize: 14
            font.weight: Font.DemiBold
            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fade } }
        }
    }
}
