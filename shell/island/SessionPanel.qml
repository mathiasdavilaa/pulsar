import QtQuick
import qs.config
import qs.components
import qs.services

// Session panel (the power button left of the settings cog on the dashboard): the
// screensaver, the lock screen, suspend, then log out, restart and shut down. Those
// last three ask first: one click arms the tile (it turns red, "Click again"), a
// second one does it; it disarms after 3 s or when the pointer leaves.
Item {
    id: root

    required property string output

    readonly property int gap: 8
    readonly property int tileW: 132
    readonly property int tileH: 92
    property string armed: "" // the tile waiting for its second click
    property string up: ""

    implicitWidth: tileW * 3 + gap * 2
    implicitHeight: header.height + 14 + tileH * 2 + gap

    // fresh each time it opens: the uptime read again, nothing armed
    Connections {
        target: ShellState
        function onViewChanged() { root.refresh(); }
        function onExpandedChanged() { root.refresh(); }
    }
    function refresh() {
        if (ShellState.expanded === output && ShellState.view === "session") {
            armed = "";
            up = Session.uptime();
        }
    }
    Component.onCompleted: up = Session.uptime()

    readonly property var actions: [
        { key: "screensaver", label: "Screensaver", code: 0xF1104 },
        { key: "lock", label: "Lock", code: 0xF033E },
        { key: "suspend", label: "Suspend", code: 0xF0904 },
        { key: "logout", label: "Log out", code: 0xF0343, ask: true },
        { key: "reboot", label: "Restart", code: 0xF0709, ask: true },
        { key: "shutdown", label: "Shut down", code: 0xF0425, ask: true }
    ]

    function run(key) {
        // the panel closes first, so the screensaver, lock screen or anything that
        // follows doesn't come back to it
        ShellState.collapse();
        if (key === "screensaver")
            Session.screensaver = true;
        else
            Session[key]();
    }

    Timer {
        id: disarm
        interval: 3000
        onTriggered: root.armed = ""
    }

    PanelHeader {
        id: header
        width: parent.width
        back: true
        output: root.output
        code: 0xF0425 // power
        title: "Session"
        subtitle: root.up ? "Up " + root.up : ""
    }

    Grid {
        anchors.bottom: parent.bottom
        columns: 3
        spacing: root.gap

        Repeater {
            model: root.actions.length
            delegate: MouseArea {
                id: tile
                required property int index
                readonly property var act: root.actions[index]
                readonly property bool isArmed: root.armed === act.key
                // the bottom row sits in the island's bottom corners
                readonly property bool bottomLeft: index === 3
                readonly property bool bottomRight: index === 5

                width: root.tileW
                height: root.tileH
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (act.ask && !isArmed) {
                        root.armed = act.key;
                        disarm.restart();
                    } else {
                        root.run(act.key);
                    }
                }
                onExited: if (isArmed) root.armed = ""

                Rectangle {
                    anchors.fill: parent
                    radius: Appearance.corner(24)
                    bottomLeftRadius: tile.bottomLeft ? Appearance.island.innerRadius : 24
                    bottomRightRadius: tile.bottomRight ? Appearance.island.innerRadius : 24
                    color: tile.isArmed ? Appearance.m3.errorContainer
                        : tile.containsMouse ? Appearance.m3.surfaceContainerHigh : Appearance.m3.surfaceContainer
                    Behavior on color { ColorAnimation { duration: Motion.fade } }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 9

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 40
                        height: 40
                        radius: Appearance.corner(20)
                        color: tile.isArmed ? Appearance.m3.error : tile.containsMouse ? Appearance.m3.primary : Appearance.m3.surfaceContainerHighest
                        Behavior on color { ColorAnimation { duration: Motion.fade } }
                        Icon {
                            anchors.centerIn: parent
                            code: tile.act.code
                            font.pixelSize: 18
                            color: tile.isArmed ? Appearance.m3.errorFg : tile.containsMouse ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
                        }
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tile.isArmed ? "Click again" : tile.act.label
                        font.weight: Font.Medium
                        color: tile.isArmed ? Appearance.m3.errorContainerFg : Appearance.m3.surfaceFg
                    }
                }
            }
        }
    }
}
