import QtQuick
import qs.config
import qs.services

// Tonal round chevron: back to the panel underneath (ShellState.stack), or to the
// dashboard when it was opened on its own.
MouseArea {
    id: root
    required property string output

    implicitWidth: 28
    implicitHeight: 28
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: ShellState.back(output) || ShellState.open(output, "dashboard")

    Rectangle {
        anchors.fill: parent
        radius: Appearance.round(width)
        color: root.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
    }
    Icon {
        anchors.centerIn: parent
        code: 0xF0141 // chevron-left
        font.pixelSize: 15
        color: Appearance.m3.surfaceFg
    }
}
