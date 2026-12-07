import QtQuick
import qs.config

// A key as it looks on the keyboard: a dark face with a hairline outline sitting on
// a slightly taller body, so its lower edge reads as the key's side (depth). The
// label is Geist Mono, small. For showing shortcuts: Keycap { text: "Esc" }.
Item {
    id: root

    property string text
    property real size: 20  // the whole key's height, side included
    // on a lit (light) surface, like a primary button: drawn in its foreground colour
    property bool inverted: false
    readonly property color ink: inverted ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg
    readonly property color edge: inverted ? Qt.alpha(Appearance.m3.primaryFg, 0.3) : Appearance.m3.outlineVariant
    readonly property real depth: Math.round(size * 0.12)

    implicitHeight: size
    implicitWidth: Math.max(size, label.implicitWidth + size * 0.6)

    // the key's body, showing below the face as its side
    Rectangle {
        anchors.fill: parent
        radius: root.size * 0.3
        color: root.inverted ? Qt.alpha(Appearance.m3.primaryFg, 0.14) : Appearance.m3.surfaceContainerHigh
        border.width: 1
        border.color: root.edge
    }
    // the face
    Rectangle {
        width: parent.width
        height: parent.height - root.depth
        radius: root.size * 0.3
        color: root.inverted ? Qt.alpha(Appearance.m3.primaryFg, 0.05) : Appearance.m3.surfaceContainer
        border.width: 1
        border.color: root.edge

        StyledText {
            id: label
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 0.5
            text: root.text
            font.family: Appearance.font.mono
            font.pixelSize: Math.round(root.size * 0.5)
            color: root.ink
        }
    }
}
