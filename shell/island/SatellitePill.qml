import QtQuick
import qs.config
import qs.components

// The one pill every satellite is made of, so they all follow one pattern:
//  - the body: black with a 1 px border (a piece of the notch), the border fading in
//    as it breaks free (`borderOpacity`), brightening on hover, or lit in an accent
//    while it calls for you (`lit`)
//  - the badge: a cookie (`badgeColor`; `badgeFill` cuts an image to it), 18 px,
//    concentric with the round end; `badge` puts things on top of it
//  - the content beside it (`content`, the default), 7 px after the badge, with
//    10 px before the far end; `naturalWidth` is what it all needs, given `contentWidth`
// MediaPill, TimerPill and AgentPill are thin layers over this.
MouseArea {
    id: root

    property real contentOpacity: 1 // fades in once it has broken free
    property real cornerRadius: height / 2
    property real borderOpacity: 1
    property bool lit: false
    property color litColor: Appearance.m3.outline
    property color badgeColor: Appearance.m3.surfaceContainerHigh
    property Item badgeFill: null
    property real badgeScale: 1
    property real badgeOpacity: 1
    property bool badgeSpinning: false // turns slowly (the record, the working mark)

    default property alias content: contentSlot.data
    property alias badge: badgeSlot.data
    readonly property alias badgeItem: badgeSlot

    readonly property real badgeSize: 18
    readonly property real gap: 7
    readonly property real endPad: 10
    property real contentWidth: 0 // what the content wants (each pill says)
    property real restHeight: 24  // its height once free (the width doesn't follow the morph)
    readonly property real naturalWidth: (restHeight - badgeSize) / 2 + badgeSize + gap + contentWidth + endPad

    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: Appearance.m3.surfaceContainerLowest
    }
    // drawn separately so it can fade in after the neck snaps
    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: "transparent"
        border.width: root.lit ? 1 : Appearance.bar.border // a lit border shows even with borders off
        border.color: root.lit ? root.litColor : root.containsMouse ? Appearance.m3.outline : Appearance.m3.outlineVariant
        opacity: root.borderOpacity
        Behavior on border.color { ColorAnimation { duration: Motion.fade } }
    }

    Item {
        anchors.fill: parent
        opacity: root.contentOpacity

        // ---- badge: a cookie concentric with the round end ----
        Item {
            id: badgeSlot
            x: (parent.height - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            width: root.badgeSize
            height: root.badgeSize
            scale: root.badgeScale
            opacity: root.badgeOpacity
            Behavior on scale { NumberAnimation { duration: 280; easing.type: Appearance.geist ? Easing.OutCubic : Easing.OutBack } }
            Behavior on opacity { NumberAnimation { duration: Motion.fade } }

            Cookie {
                id: disc
                anchors.fill: parent
                waves: 8
                amplitude: 0.1
                // an album cover: a small square in the Geist style
                squareInGeist: root.badgeFill !== null
                fill: root.badgeFill
                color: root.badgeColor
                RotationAnimation on rotation {
                    running: root.badgeSpinning && root.visible && !Appearance.geist
                    loops: Animation.Infinite
                    from: disc.rotation
                    to: disc.rotation + 360
                    duration: 9000
                }
            }
        }

        // ---- content ----
        Item {
            id: contentSlot
            anchors.left: badgeSlot.right
            anchors.leftMargin: root.gap
            anchors.right: parent.right
            anchors.rightMargin: root.endPad
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height
        }
    }
}
