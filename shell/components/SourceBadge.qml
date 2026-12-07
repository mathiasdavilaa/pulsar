import QtQuick
import qs.config

// Where an app comes from, as a small mark: a Font Logos glyph (`info.code`), or a
// drawn logo where no font has one (`info.shape`: "flatpak"). `info` comes from
// Launcher.badgeOf(); null shows nothing.
Item {
    id: root

    property var info: null
    property color color: Appearance.m3.outline
    property real size: 14

    visible: info !== null
    implicitWidth: size
    implicitHeight: size

    Icon {
        anchors.centerIn: parent
        visible: (root.info?.code ?? 0) > 0
        code: root.info?.code ?? 0
        font.pixelSize: root.size
        color: root.color
    }
    FlatpakMark {
        anchors.centerIn: parent
        visible: root.info?.shape === "flatpak"
        size: root.size
        color: root.color
    }
}
