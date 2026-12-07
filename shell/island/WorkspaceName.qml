import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Switching to a workspace that has a name (Settings → Workspaces) shows it for a
// second on a cookie: the workspace indicator's own shape, doing what it does
// there. It rolls in from the side you came from (clockwise going right, counter-
// clockwise going left), waits, and rolls on out the way it was going. Another
// switch while it shows rolls it in place, like the indicator.
// Two styles (Settings.workspaceNameStyle): "subtle", a small cookie with the
// number and the name beside it, low on the screen, only to tell where you are;
// "cookie", a big one with both inside. It reserves no space and takes no input.
PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property var active: Niri.activeWorkspaceOn(modelData.name)
    property var lastWs: null

    // taken when it shows, so changing the setting never reshapes it mid-roll
    property bool big: false
    readonly property int size: big ? 148 : 30
    readonly property real radius: size / 2
    readonly property int travel: big ? 150 : 48 // how far it rolls in and out

    property int number: 0
    property string label: ""
    property int dir: 1           // +1 rightward, -1 leftward
    property real offset: 0       // x along the roll; the turn follows it
    property real spin: 0         // extra turns from rolling in place
    property real textOpacity: 1  // dips while the text swaps
    property bool showing: false  // mapped (rolling in, waiting or rolling out)

    anchors.bottom: true
    margins.bottom: big ? 72 : 16
    implicitWidth: face.width + 2 * travel + 8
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
        const name = Settings.workspaceName(ws);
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
        big = Settings.workspaceNameStyle === "cookie";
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
        NumberAnimation { target: root; property: "textOpacity"; to: 0; duration: Motion.fade }
        ScriptAction { script: { root.label = swap.name; root.number = swap.idx; } }
        NumberAnimation { target: root; property: "textOpacity"; to: 1; duration: Motion.fade }
    }

    // rolls in place ease into place
    property real spinShown: spin
    Behavior on spinShown { NumberAnimation { duration: Motion.move; easing.type: Easing.OutCubic } }

    // the cookie and, in the subtle style, the name beside it
    Item {
        id: face
        width: root.big ? root.size : root.size + 8 + sideName.width
        height: root.size
        x: (root.width - width) / 2 + root.offset
        anchors.verticalCenter: parent.verticalCenter

        Item {
            id: disc
            width: root.size
            height: root.size

            // rolling: the turn is the distance over the radius (plus any rolls in place)
            Item {
                anchors.fill: parent
                rotation: root.offset / root.radius * 180 / Math.PI + root.spinShown

                // the 1 px outline the notch's pieces have: a cookie behind, a pixel bigger
                Cookie {
                    anchors.fill: parent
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
                anchors.centerIn: parent
                spacing: 4
                opacity: root.textOpacity

                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.number
                    font.family: Appearance.font.mono
                    font.pixelSize: root.big ? 34 : 13
                    font.weight: Font.DemiBold
                    color: Appearance.m3.primary
                }
                Caps {
                    visible: root.big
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

        // subtle: the name beside the cookie, outlined so it reads on anything
        Caps {
            id: sideName
            visible: !root.big
            x: root.size + 8
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 220)
            elide: Text.ElideRight
            opacity: root.textOpacity
            text: root.label
            font.pixelSize: 11
            color: Appearance.m3.surfaceFg
            style: Text.Outline
            styleColor: Appearance.m3.surfaceContainerLowest
        }
    }
}
