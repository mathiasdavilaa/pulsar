import QtQuick
import qs.config

Text {
    color: Appearance.color.text
    font.family: Appearance.font.family
    font.pixelSize: Appearance.font.size
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
    // Geist sets headings tight: -0.02em from 15 px up
    font.letterSpacing: Appearance.geist && font.pixelSize >= 15 && font.family !== Appearance.font.mono ? -font.pixelSize * 0.02 : 0

    Behavior on color { ColorAnimation { duration: Motion.fade } }
}
