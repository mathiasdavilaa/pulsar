import QtQuick
import qs.config

// A row in a panel's list, as a pill: an optional icon (a glyph, or any item put in
// `iconItem`), a title, an optional subtitle, and whatever goes in `trailing` at the
// far end (buttons, a check, a figure). `current` raises it (the chosen device, the
// connected network). A click anywhere else on it emits `clicked`.
MouseArea {
    id: r

    property int code: 0
    property string title
    property string subtitle
    property bool current: false
    property bool dimmed: false
    default property alias trailing: slot.data
    property alias iconItem: iconSlot.data

    width: parent ? parent.width : 0
    height: subtitle !== "" ? 48 : 40
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: Appearance.round(height)
        color: r.current ? Appearance.m3.surfaceContainerHighest
            : r.containsMouse ? Appearance.m3.surfaceContainerHigh : Appearance.m3.surfaceContainer
        Behavior on color { ColorAnimation { duration: Motion.hover } }
        // a fine border, as Geist draws its cards
        border.width: Appearance.geist ? 1 : 0
        border.color: Appearance.m3.outlineVariant
    }
    // the icon, centred where the pill's round end is
    Item {
        id: iconSlot
        x: (r.height - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: r.code !== 0 || children.length > 1 ? 20 : 0
        height: 20
        Icon {
            anchors.centerIn: parent
            visible: r.code !== 0
            code: r.code
            font.pixelSize: 15
            color: r.current ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
        }
    }
    Column {
        anchors.left: parent.left
        anchors.leftMargin: iconSlot.width > 0 ? r.height : 16
        anchors.right: slot.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        opacity: r.dimmed ? 0.55 : 1
        StyledText {
            width: parent.width
            text: r.title
            elide: Text.ElideRight
            font.weight: r.current ? Font.DemiBold : Font.Normal
            color: r.current ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
        }
        StyledText {
            width: parent.width
            visible: r.subtitle !== ""
            text: r.subtitle
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.small
            color: Appearance.m3.outline
        }
    }
    Row {
        id: slot
        anchors.right: parent.right
        anchors.rightMargin: (r.height - 28) / 2
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
    }
}
