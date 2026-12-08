import QtQuick
import qs.config

// A panel tile in the control center's look: a pill whose icon sits in a circle
// concentric with its round end, a title over a subtitle, an optional chevron; lit in
// the accent when on (or open). The panels' building block (sound, network, …).
MouseArea {
    id: t

    property int code
    property string title
    property string subtitle
    property bool lit: false
    property bool chevron: false
    property bool busy: false // working on it: the icon breathes

    implicitHeight: 56
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: Appearance.round(height)
        color: t.lit ? Appearance.m3.primary : t.containsMouse ? Appearance.m3.surfaceContainerHigh : Appearance.m3.surfaceContainer
        Behavior on color { ColorAnimation { duration: Motion.fade } }
        // a fine border, as Geist draws its cards
        border.width: Appearance.geist && !t.lit ? 1 : 0
        border.color: Appearance.m3.outlineVariant
    }
    Rectangle {
        id: badge
        x: (t.height - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: t.height - 16
        height: width
        radius: Appearance.round(width)
        color: t.lit ? Qt.alpha(Appearance.m3.primaryFg, 0.12) : Appearance.m3.surfaceContainerHighest
        Icon {
            anchors.centerIn: parent
            code: t.code
            font.pixelSize: 17
            color: t.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
            SequentialAnimation on opacity {
                running: t.busy
                loops: Animation.Infinite
                onRunningChanged: if (!running) parent.opacity = 1
                NumberAnimation { to: 0.35; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
            }
        }
    }
    Column {
        anchors.left: badge.right
        anchors.leftMargin: 10
        anchors.right: arrow.visible ? arrow.left : parent.right
        anchors.rightMargin: arrow.visible ? 4 : 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        StyledText {
            width: parent.width
            text: t.title
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            color: t.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
        }
        StyledText {
            width: parent.width
            visible: t.subtitle !== ""
            text: t.subtitle
            font.pixelSize: Appearance.font.small
            elide: Text.ElideRight
            color: t.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg
            opacity: t.lit ? 0.75 : 1
        }
    }
    Icon {
        id: arrow
        visible: t.chevron
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        code: 0xF0142 // chevron-right
        rotation: t.lit ? 90 : 0
        font.pixelSize: 16
        color: t.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg
        Behavior on rotation { Anim {} }
    }
}
