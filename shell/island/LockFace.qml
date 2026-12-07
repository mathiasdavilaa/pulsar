import QtQuick
import QtQuick.Effects
import Quickshell
import qs.config
import qs.components
import qs.services

// What the lock screen shows on each monitor (island/LockScreen.qml puts it on a
// WlSessionLockSurface; it's an Item of its own so it can be looked at offscreen):
// the wallpaper blurred and dimmed, the time, the date, and a password pill that
// shakes when the password is wrong. Enter tries it, Esc clears it.
Item {
    id: face

    function focusField() {
        field.forceActiveFocus();
    }

    // the wallpaper, blurred and dimmed
    Image {
        id: wall
        anchors.fill: parent
        source: Wallpapers.current ? "file://" + Wallpapers.current.split("/").map(encodeURIComponent).join("/") : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wall
        blurEnabled: true
        blur: 1
        blurMax: 64
        brightness: -0.35
        saturation: -0.1
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -40
        spacing: 6

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Appearance.locale.toString(clock.date, Settings.timeFormat)
            font.pixelSize: 120
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
            color: Appearance.m3.surfaceFg
        }
        Caps {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Appearance.locale.toString(clock.date, "dddd, d MMMM")
            font.pixelSize: 13
            color: Appearance.m3.surfaceFg
        }
    }

    // the password pill
    Item {
        id: pillBox
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.22
        width: 320
        height: 48 + 30

        Rectangle {
            id: pill
            width: parent.width
            height: 48
            radius: height / 2
            color: Appearance.m3.surfaceContainerLowest
            opacity: 0.92
            border.width: 1
            border.color: Lock.error !== "" ? Appearance.m3.error : field.activeFocus ? Appearance.m3.outline : Appearance.color.border

            Icon {
                id: padlock
                x: (pill.height - width) / 2 + 4
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF033E // lock
                font.pixelSize: 16
                color: Appearance.m3.surfaceVariantFg
            }
            TextInput {
                id: field
                anchors.left: padlock.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                echoMode: TextInput.Password
                passwordCharacter: "•"
                enabled: !Lock.checking
                focus: true
                clip: true
                font.family: Appearance.font.family
                font.pixelSize: 16
                font.letterSpacing: 2
                color: Appearance.m3.surfaceFg
                onAccepted: {
                    Lock.tryUnlock(text);
                    text = "";
                }
                Keys.onEscapePressed: text = ""
                onTextEdited: Lock.error = ""
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: field.text === ""
                    text: Lock.checking ? "Checking…" : "Password"
                    color: Appearance.m3.outline
                }
            }
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: pill.height + 12
            text: Lock.error
            color: Appearance.m3.error
            font.pixelSize: Appearance.font.small
        }

        // a wrong password shakes the pill
        SequentialAnimation {
            id: shake
            NumberAnimation { target: pill; property: "x"; to: -12; duration: 50 }
            NumberAnimation { target: pill; property: "x"; to: 10; duration: 70 }
            NumberAnimation { target: pill; property: "x"; to: -6; duration: 70 }
            NumberAnimation { target: pill; property: "x"; to: 0; duration: 60 }
        }
        Connections {
            target: Lock
            function onFailuresChanged() {
                if (Lock.failures > 0)
                    shake.restart();
            }
        }
    }

}
