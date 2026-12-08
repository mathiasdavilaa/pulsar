import QtQuick
import qs.config

// A figure in a panel: a small caps label over its value (in Geist Mono), in a pill
// card; `warn` turns the value to the error colour.
Rectangle {
    id: f

    property string label
    property string value
    property bool warn: false

    height: 48
    radius: Appearance.corner(18)
    color: Appearance.m3.surfaceContainer
    // a fine border, as Geist draws its cards
    border.width: Appearance.geist ? 1 : 0
    border.color: Appearance.m3.outlineVariant

    Column {
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Caps {
            text: f.label
            font.pixelSize: 9
            color: Appearance.m3.outline
        }
        StyledText {
            width: parent.width
            elide: Text.ElideRight
            text: f.value
            font.family: Appearance.font.mono
            font.pixelSize: Appearance.font.small
            color: f.warn ? Appearance.m3.error : Appearance.m3.surfaceFg
        }
    }
}
