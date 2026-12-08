import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.config
import qs.components
import qs.services

// One notification, in one row as an incoming call is on a phone (after impasto's
// island): the picture in a cookie, the title with the app and its age at the far
// end, up to two lines of body, and up to two short buttons at the row's end (the
// first lit). More or longer buttons share the width in a row underneath.
//  - picture: the sender's (a contact, a site) with the app's mark on its corner;
//    with none, the app's icon on a tonal cookie; else a bell. A critical one is
//    ringed in the error colour.
//  - the "default" action isn't a button: clicking the notification runs it
//    (NotifToast and the panel call `Notifs.activate`).
// Used by the island's pop-up and by the notifications panel (`expanded`: up to
// eight lines of body, and × to dismiss).
Item {
    id: root

    required property var notification
    property real now: Date.now()
    property bool expanded: false
    property bool showDismiss: true
    property bool showApp: true // the panel groups by app, so its cards leave it out
    property string extra: "" // after the age (the pop-up's "+2")
    readonly property bool critical: notification?.urgency === NotificationUrgency.Critical

    readonly property string photo: notification ? Notifs.photo(notification) : ""
    readonly property string appIcon: notification ? Notifs.appIcon(notification) : ""
    readonly property var buttons: notification ? Notifs.buttons(notification) : []
    // short enough, together, to sit at the row's end beside the text
    readonly property bool inline: buttons.length > 0 && buttons.length <= 2
        && buttons.reduce((n, b) => n + String(b.text).length, 0) <= 16

    property real faceSize: 44 // the toast uses 36: concentric with the notch (32 − its 14 px pad)
    readonly property real rowH: Math.max(faceSize, col.implicitHeight)
    implicitHeight: rowH + (under.visible ? under.height + 10 : 0)

    // ---- the picture ----
    Item {
        id: face
        width: root.faceSize
        height: root.faceSize
        y: (root.rowH - height) / 2

        // the sender's picture, cut to a cookie (a hidden image feeds the shape)
        Image {
            id: photoImg
            width: parent.width
            height: parent.height
            visible: false
            source: root.photo
            sourceSize: Qt.size(96, 96)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        readonly property bool hasPhoto: photoImg.status === Image.Ready
        Cookie {
            anchors.fill: parent
            amplitude: 0.07
            fill: face.hasPhoto ? photoImg : null
            color: Appearance.m3.surfaceContainerHigh
        }
        // no picture: the app's own icon, else a bell
        IconImage {
            id: appImg
            anchors.centerIn: parent
            implicitSize: 26
            visible: !face.hasPhoto && root.appIcon !== ""
            source: face.hasPhoto ? "" : root.appIcon
            asynchronous: true
        }
        Icon {
            anchors.centerIn: parent
            visible: !face.hasPhoto && root.appIcon === ""
            code: root.critical ? 0xF0026 : 0xF009A // alert / bell
            font.pixelSize: 18
            color: root.critical ? Appearance.m3.error : Appearance.m3.surfaceVariantFg
        }
        // critical: a ring around it, in the error colour
        CookieRing {
            visible: root.critical
            anchors.fill: parent
            anchors.margins: -3
            amplitude: 0.07
            value: 1
            thickness: 2
            color: Appearance.m3.error
        }
        // the app's mark on the photo's corner
        Cookie {
            visible: face.hasPhoto && root.appIcon !== ""
            width: 20
            height: 20
            x: -3
            y: parent.height - height + 3
            amplitude: 0.1
            color: Appearance.m3.surfaceContainerHighest
            IconImage {
                anchors.centerIn: parent
                implicitSize: 13
                source: parent.visible ? root.appIcon : ""
                asynchronous: true
            }
        }
    }

    // ---- the text ----
    Column {
        id: col
        anchors.left: face.right
        anchors.leftMargin: 14
        anchors.right: btns.visible ? btns.left : close.visible ? close.left : parent.right
        anchors.rightMargin: btns.visible ? 12 : 4
        y: (root.rowH - implicitHeight) / 2
        spacing: 2

        Item {
            width: parent.width
            height: title.implicitHeight
            StyledText {
                id: title
                width: parent.width - (meta.visible ? meta.implicitWidth + 10 : 0)
                text: root.notification?.summary || root.notification?.appName || "Notification"
                elide: Text.ElideRight
                font.weight: Font.DemiBold
            }
            // which app, and when; not beside buttons, which already fill the end
            Caps {
                id: meta
                visible: !btns.visible
                anchors.right: parent.right
                anchors.baseline: title.baseline
                readonly property string age: root.notification ? Notifs.ago(root.notification, root.now) : ""
                text: [root.showApp ? root.notification?.appName ?? "" : "", age, root.extra].filter(s => s !== "").join(" · ")
                color: root.critical ? Appearance.m3.error : Appearance.m3.outline
            }
        }
        StyledText {
            width: parent.width
            visible: text !== ""
            text: root.notification?.body ?? ""
            // apps send markup (the server says it supports it): drawn, not shown as tags
            textFormat: Text.StyledText
            onLinkActivated: link => Qt.openUrlExternally(link)
            wrapMode: Text.Wrap
            maximumLineCount: root.expanded ? 8 : 2
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.small + 1
            color: Appearance.m3.surfaceVariantFg
        }
    }

    // ---- × (the panel) ----
    MouseArea {
        id: close
        visible: root.showDismiss
        anchors.right: parent.right
        y: col.y - 4
        width: 24
        height: 24
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.notification) Notifs.dismiss(root.notification)
        Rectangle {
            anchors.fill: parent
            radius: Appearance.round(width)
            color: close.containsMouse ? Appearance.m3.surfaceContainerHighest : "transparent"
        }
        Icon {
            anchors.centerIn: parent
            code: 0xF0156 // close
            font.pixelSize: 12
            color: Appearance.m3.surfaceVariantFg
        }
    }

    // ---- buttons: at the row's end when short, else a row underneath ----
    Row {
        id: btns
        visible: root.inline
        anchors.right: close.visible ? close.left : parent.right
        anchors.rightMargin: close.visible ? 6 : 0
        y: (root.rowH - 30) / 2
        spacing: 6
        Repeater {
            model: btns.visible ? root.buttons : []
            delegate: ActionButton {
                required property var modelData
                required property int index
                action: modelData
                lit: index === 0
            }
        }
    }
    Row {
        id: under
        visible: root.buttons.length > 0 && !root.inline
        y: root.rowH + 10
        width: parent.width
        height: 32
        spacing: 6
        Repeater {
            model: under.visible ? root.buttons : []
            delegate: ActionButton {
                required property var modelData
                required property int index
                action: modelData
                lit: index === 0
                height: 32
                width: (under.width - under.spacing * (root.buttons.length - 1)) / root.buttons.length
            }
        }
    }

    component ActionButton: MouseArea {
        id: ab
        property var action
        property bool lit: false
        width: abText.implicitWidth + 24
        height: 30
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ab.action.invoke()
        Rectangle {
            anchors.fill: parent
            radius: Appearance.round(height)
            color: ab.lit ? (ab.containsMouse ? Appearance.color.accentHover : Appearance.m3.primary)
                : ab.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }
        StyledText {
            id: abText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, ab.width - 16)
            elide: Text.ElideRight
            text: ab.action?.text ?? ""
            font.pixelSize: Appearance.font.small + 1
            font.weight: Font.Medium
            color: ab.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
        }
    }
}
