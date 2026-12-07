import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// The island at rest (saneAspect's compact notch, Zenith colors): workspace dots
// on the left, the time centered and, on the right, a small bell while
// notifications wait unseen. No status icons otherwise; the notch
// keeps a fixed width so it doesn't jitter as workspaces come and go.
Item {
    id: root

    required property string output

    implicitWidth: 200
    implicitHeight: Appearance.island.compactH

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    WorkspaceDots {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        output: root.output
        slot: 14
        cookieSize: 16
    }

    StyledText {
        anchors.centerIn: parent
        text: Appearance.locale.toString(clock.date, Settings.timeFormat)
        font.pixelSize: 14
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }

    // a small bell while notifications wait unseen (gone once the panel is opened)
    Icon {
        readonly property bool lit: Notifs.unseen > 0
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        code: 0xF009A // bell
        font.pixelSize: 11
        color: Appearance.m3.surfaceFg
        opacity: lit ? 1 : 0
        scale: lit ? 1 : 0.6
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Motion.fade } }
        Behavior on scale { Anim {} }
    }
}
