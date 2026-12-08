import QtQuick
import qs.config

// Thin progress bar: accent fill on a dark track. `warn` turns it red.
Rectangle {
    id: root
    property real value: 0 // 0..1
    property bool warn: false

    implicitHeight: 6
    radius: Appearance.round(height)
    color: Appearance.m3.surfaceContainerHighest

    Rectangle {
        width: Math.max(parent.height, parent.width * Math.max(0, Math.min(1, root.value)))
        height: parent.height
        radius: parent.radius
        color: root.warn ? Appearance.m3.error : Appearance.m3.primary
        Behavior on width { Anim {} }
    }
}
