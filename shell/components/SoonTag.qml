import QtQuick
import qs.config

// The "soon" tag for settings that are planned but not there yet: spaced caps
// in a small outlined pill (`lit` on a lit background).
Rectangle {
    property bool lit: false
    width: soonText.implicitWidth + 14
    height: 20
    radius: Appearance.round(height)
    color: "transparent"
    border.width: 1
    border.color: lit ? Appearance.m3.primaryFg : Appearance.m3.outlineVariant
    Caps {
        id: soonText
        anchors.centerIn: parent
        text: "soon"
        color: parent.lit ? Appearance.m3.primaryFg : Appearance.m3.outline
    }
}
