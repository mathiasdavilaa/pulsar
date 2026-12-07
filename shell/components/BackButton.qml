import QtQuick
import qs.config
import qs.services

// Tonal round chevron that takes a notch panel back to the dashboard.
MouseArea {
    id: root
    required property string output

    implicitWidth: 28
    implicitHeight: 28
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: ShellState.open(output, "dashboard")

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
    }
    Icon {
        anchors.centerIn: parent
        code: 0xF0141 // chevron-left
        font.pixelSize: 15
        color: Appearance.m3.surfaceFg
    }
}
