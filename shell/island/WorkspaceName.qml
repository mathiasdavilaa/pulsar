import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Switching to a workspace that has a name (Settings → Workspaces) shows it for a
// second on a big cookie low on the screen: the workspace indicator's own shape,
// doing what it does there. It rolls in from the side you came from (clockwise
// going right, counter-clockwise going left), waits, and rolls on out the way it
// was going. Another switch while it shows rolls it in place, like the indicator.
// It reserves no space and takes no input. Off with Settings.workspaceSwitchCookie.
PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property var active: Niri.activeWorkspaceOn(modelData.name)
    property var lastWs: null

    readonly property int size: 148
    readonly property real radius: size / 2
    readonly property int travel: 150 // how far it rolls in and out

    property int number: 0
    property string label: ""
    property int dir: 1           // +1 rightward, -1 leftward
    property real offset: 0       // x along the roll; the turn follows it
    property real spin: 0         // extra turns from rolling in place
    property bool showing: false  // mapped (rolling in, waiting or rolling out)

    anchors.bottom: true
    margins.bottom: 72
    implicitWidth: size + 2 * travel + 8
    implicitHeight: size + 8
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "shell-workspace-name"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    visible: showing

    onActiveChanged: {
        const ws = active;
        if (!ws || ws.id === lastWs?.id)
            return;
        const prev = lastWs;
        lastWs = ws;
        if (prev === null) // the shell starting, not a switch
            return;
        const name = Settings.workspaceSwitchCookie ? Settings.workspaceName(ws) : "";
        if (name === "") {
            if (showing && !leave.running) {
                enter.stop();
                hold.stop();
                leave.start();
            }
            return;
        }
        show(name, ws.idx, prev.output === ws.output && ws.idx < prev.idx ? -1 : 1);
    }

    function show(name, idx, direction) {
        if (showing && !leave.running) {
            // already up: roll in place to the new one
            spin += direction * 45;
            swap.name = name;
            swap.idx = idx;
            swap.restart();
            hold.restart();
            return;
        }
        leave.stop();
        dir = direction;
        number = idx;
        label = name;
        offset = -dir * travel;
        face.opacity = 0;
        showing = true;
        enter.restart();
    }

    SequentialAnimation {
        id: enter
        ParallelAnimation {
            NumberAnimation { target: root; property: "offset"; to: 0; duration: Motion.move; easing.type: Easing.OutCubic }
            NumberAnimation { target: face; property: "opacity"; to: 1; duration: Motion.move * 0.6 }
        }
        ScriptAction { script: hold.restart() }
    }

    Timer {
        id: hold
        interval: 1000
        onTriggered: leave.start()
    }

    SequentialAnimation {
        id: leave
        ParallelAnimation {
            NumberAnimation { target: root; property: "offset"; to: root.dir * root.travel; duration: Motion.move * 0.8; easing.type: Easing.InCubic }
            NumberAnimation { target: face; property: "opacity"; to: 0; duration: Motion.move * 0.8; easing.type: Easing.InCubic }
        }
        ScriptAction { script: root.showing = false }
    }

    // the text changes halfway through a roll in place
    SequentialAnimation {
        id: swap
        property string name
        property int idx
        NumberAnimation { target: content; property: "opacity"; to: 0; duration: Motion.fade }
        ScriptAction { script: { root.label = swap.name; root.number = swap.idx; } }
        NumberAnimation { target: content; property: "opacity"; to: 1; duration: Motion.fade }
    }

    Item {
        id: face
        width: root.size
        height: root.size
        x: (root.width - width) / 2 + root.offset
        anchors.verticalCenter: parent.verticalCenter

        // rolling: the turn is the distance over the radius (plus any rolls in place)
        Item {
            anchors.fill: parent
            rotation: root.offset / root.radius * 180 / Math.PI + root.spinShown

            // the 1 px outline the notch's pieces have: a slightly bigger cookie behind
            Cookie {
                anchors.centerIn: parent
                width: root.size
                height: root.size
                visible: Appearance.bar.border > 0
                color: Appearance.color.border
            }
            Cookie {
                anchors.centerIn: parent
                width: root.size - 2 * Appearance.bar.border
                height: width
                color: Appearance.m3.surfaceContainerLowest
            }
        }

        // the words stay upright
        Column {
            id: content
            anchors.centerIn: parent
            spacing: 4

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.number
                font.family: Appearance.font.mono
                font.pixelSize: 34
                font.weight: Font.DemiBold
                color: Appearance.m3.primary
            }
            Caps {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, root.size - 44)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: root.label
                color: Appearance.m3.surfaceFg
            }
        }
    }

    // rolls in place ease into place
    property real spinShown: spin
    Behavior on spinShown { NumberAnimation { duration: Motion.move; easing.type: Easing.OutCubic } }
}
