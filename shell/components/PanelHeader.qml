import QtQuick
import qs.config
import qs.services

// Header shared by the notch panels (after the status-panel references): an
// optional back chevron, a big glyph, a bold title over a spaced-caps subtitle,
// and a slot on the right (a big figure, a switch...).
Item {
    id: root
    property int code
    property string title
    property string subtitle
    property bool back: false
    property string output: ""
    default property alias trailing: slot.data

    implicitHeight: 44

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12

        BackButton {
            visible: root.back
            anchors.verticalCenter: parent.verticalCenter
            output: root.output
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            code: root.code
            font.pixelSize: 24
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            StyledText {
                text: root.title
                font.pixelSize: 16
                // Geist sets headings tight (−0.02em); a fixed value, never from the font itself (that loops)
                font.letterSpacing: Appearance.geist ? -0.32 : 0
                font.weight: Font.DemiBold
            }
            Caps {
                visible: text !== ""
                text: root.subtitle
            }
        }
    }

    Item {
        id: slot
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }
}
