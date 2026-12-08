import QtQuick
import qs.config

// A small text button as a pill (lit: the accent; danger: the error colour).
MouseArea {
    id: tp
    property string text
    property bool lit: false
    property bool danger: false
    width: tpText.implicitWidth + 24
    height: 28
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    Rectangle {
        anchors.fill: parent
        radius: Appearance.round(height)
        color: tp.danger ? (tp.containsMouse ? Appearance.m3.error : Appearance.m3.errorContainer)
            : tp.lit ? Appearance.m3.primary
            : tp.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
    }
    StyledText {
        id: tpText
        anchors.centerIn: parent
        text: tp.text
        font.pixelSize: Appearance.font.small
        font.weight: Font.Medium
        color: tp.danger ? (tp.containsMouse ? Appearance.m3.errorFg : Appearance.m3.errorContainerFg)
            : tp.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
    }
}
