import QtQuick
import qs.config

// A round tonal button with an icon; lit in the accent when on, or in the error colour
// for a destructive action (`danger`).
MouseArea {
    id: rb

    property int size: 40
    property int code
    property bool lit: false
    property bool danger: false

    width: size
    height: size
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: Appearance.round(width)
        color: rb.danger ? (rb.containsMouse ? Appearance.m3.error : Appearance.m3.errorContainer)
            : rb.lit ? Appearance.m3.primary
            : rb.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
        Behavior on color { ColorAnimation { duration: Motion.fade } }
    }
    Icon {
        anchors.centerIn: parent
        code: rb.code
        font.pixelSize: Math.round(rb.size * 0.4)
        color: rb.danger ? (rb.containsMouse ? Appearance.m3.errorFg : Appearance.m3.errorContainerFg)
            : rb.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
    }
}
