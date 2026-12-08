import QtQuick
import qs.config

// Segmented buttons as tonal pills; the selected one is lit with the accent.
// model: [{ key, label, code? }]
Row {
    id: root
    property var model: []
    property string current: ""
    property real segmentWidth: 0 // 0 = fit the label
    signal picked(string key)

    spacing: 6

    Repeater {
        model: root.model.length
        delegate: MouseArea {
            id: seg
            required property int index
            readonly property var item: root.model[index]
            readonly property bool selected: item.key === root.current
            readonly property color fg: seg.selected ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg

            width: root.segmentWidth > 0 ? root.segmentWidth : segRow.implicitWidth + 24
            height: 34
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.picked(item.key)

            Rectangle {
                anchors.fill: parent
                radius: Appearance.round(height)
                color: seg.selected ? Appearance.m3.primary
                    : seg.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                Behavior on color { ColorAnimation { duration: Motion.fade } }
            }
            Row {
                id: segRow
                anchors.centerIn: parent
                spacing: 7
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: (seg.item.code ?? 0) > 0
                    code: seg.item.code ?? 0
                    font.pixelSize: 13
                    color: seg.fg
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: seg.item.label
                    font.family: Appearance.geist ? Appearance.font.family : Appearance.font.mono
                    font.pixelSize: Appearance.font.small
                    font.weight: seg.selected ? Font.Medium : Font.Normal
                    color: seg.fg
                }
            }
        }
    }
}
