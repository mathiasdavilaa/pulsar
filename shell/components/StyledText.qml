import QtQuick
import qs.config

Text {
    color: Appearance.color.text
    font.family: Appearance.font.family
    font.pixelSize: Appearance.font.size
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering

    Behavior on color { ColorAnimation { duration: Motion.fade } }
}
