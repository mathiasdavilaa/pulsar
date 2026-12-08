import QtQuick
import qs.config
import qs.components
import qs.services

// The island's pop-up for a new notification: the notch grows into one card
// for a few seconds (Island times it; hovering holds it). A click runs its default
// action, or opens the notifications panel when it has none; a right-click puts it
// away (it stays in the panel); its buttons work in place.
Item {
    id: root

    property var notification: null
    property int more: 0 // more from the same app arrived while it showed: "+N"
    signal opened
    signal closed // right-click: hide the pop-up, keep the notification

    implicitWidth: 440
    implicitHeight: card.implicitHeight

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        // left: the notification's default action (the app takes you to what it was
        // about) and the pop-up goes; with none, the notifications panel
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.closed();
            else if (root.notification && Notifs.activate(root.notification))
                root.closed();
            else
                root.opened();
        }
    }
    NotifCard {
        id: card
        width: parent.width
        notification: root.notification
        showDismiss: false // right-click closes the pop-up instead
        extra: root.more > 0 ? "+" + root.more : ""
        faceSize: (Appearance.island.dashRadius - Appearance.island.pad) * 2 // concentric with the notch's corner
    }
}
