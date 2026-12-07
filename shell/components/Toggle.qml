import QtQuick
import qs.config

// On/off switch: the track fills with the accent when on and the knob, dark,
// grows a little (an M3 switch).
MouseArea {
    id: root
    property bool checked: false
    signal toggled

    implicitWidth: 44
    implicitHeight: 24
    cursorShape: Qt.PointingHandCursor
    onClicked: toggled()

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Appearance.m3.primary : Appearance.m3.surfaceContainerHighest
        Behavior on color { ColorAnimation { duration: Motion.fade } }
    }
    Rectangle {
        property real size: root.checked ? root.height - 8 : root.height - 12
        x: root.checked ? root.width - size - (root.height - size) / 2 : (root.height - size) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: size
        height: size
        radius: size / 2
        color: root.checked ? Appearance.m3.primaryFg : Appearance.m3.outline
        Behavior on x { Anim {} }
        Behavior on size { Anim {} }
        Behavior on color { ColorAnimation { duration: Motion.fade } }
    }
}
