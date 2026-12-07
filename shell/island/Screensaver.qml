import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// The screensaver (Session.screensaver; the session panel or `pulsar call screensaver`):
// on every monitor, the wallpaper dimmed and slowly drifting (a long, gentle zoom and
// pan), and the time with the date, which glides to a new spot every so often so
// nothing stays burned in. Any key, click or pointer move ends it.
PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "shell-screensaver"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Session.screensaver ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: Session.screensaver || fade.opacity > 0

    // the first moments ignore the pointer: the window appearing under it isn't a move
    property bool armed: false
    onVisibleChanged: {
        armed = false;
        if (visible) {
            arm.restart();
            keys.forceActiveFocus();
        }
    }
    Timer {
        id: arm
        interval: 700
        onTriggered: root.armed = true
    }
    function wake() {
        if (armed)
            Session.screensaver = false;
    }

    Rectangle {
        id: fade
        anchors.fill: parent
        color: "black"
        opacity: Session.screensaver ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Session.screensaver ? 900 : 250; easing.type: Easing.InOutQuad } }
        clip: true

        // the wallpaper, dim, zooming and panning very slowly back and forth
        Image {
            id: wall
            width: parent.width
            height: parent.height
            source: Wallpapers.current ? "file://" + Wallpapers.current.split("/").map(encodeURIComponent).join("/") : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: 0.35
            transformOrigin: Item.Center
            property real drift: 0
            scale: 1.08 + drift * 0.1
            x: (drift - 0.5) * parent.width * 0.04
            SequentialAnimation on drift {
                running: Session.screensaver
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: 1; duration: 40000; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1; to: 0; duration: 40000; easing.type: Easing.InOutSine }
            }
        }

        // the time, gliding to a new spot every 15 s
        Column {
            id: stamp
            spacing: 4
            property real px: 0.5
            property real py: 0.45
            x: px * (parent.width - width)
            y: py * (parent.height - height)
            Behavior on px { NumberAnimation { duration: 6000; easing.type: Easing.InOutSine } }
            Behavior on py { NumberAnimation { duration: 6000; easing.type: Easing.InOutSine } }

            SystemClock {
                id: clock
                precision: SystemClock.Minutes
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Appearance.locale.toString(clock.date, Settings.timeFormat)
                font.pixelSize: 96
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
                color: Appearance.m3.surfaceFg
                opacity: 0.85
            }
            Caps {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Appearance.locale.toString(clock.date, "dddd, d MMMM")
                font.pixelSize: 12
                color: Appearance.m3.surfaceFg
                opacity: 0.7
            }
        }
        Timer {
            running: Session.screensaver
            repeat: true
            interval: 15000
            onTriggered: {
                stamp.px = 0.1 + Math.random() * 0.8;
                stamp.py = 0.1 + Math.random() * 0.8;
            }
        }
    }

    // any input wakes it
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        cursorShape: Qt.BlankCursor
        onPositionChanged: root.wake()
        onPressed: root.wake()
        onWheel: root.wake()
    }
    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            root.wake();
            event.accepted = true;
        }
    }
}
