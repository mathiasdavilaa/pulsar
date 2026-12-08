import QtQuick
import qs.config
import qs.components
import qs.services

// The media satellite (a SatellitePill): the album art cut to the badge's cookie,
// turning like a record while it plays; beside it a lit 4-bar equalizer. Paused,
// the outer bars shrink away and the middle two stand as a pause sign (‖), and the
// record stops, dims and sits back. Click grows it into the media panel (Island
// puts MediaView over it); scroll skips tracks.
SatellitePill {
    id: root

    signal activated

    onClicked: activated()
    onWheel: wheel => wheel.angleDelta.y < 0 ? Media.next() : Media.previous()

    badgeFill: art.status === Image.Ready ? art : null
    badgeSpinning: Media.playing
    badgeOpacity: Media.playing ? 1 : 0.55
    badgeScale: Media.playing ? 1 : 0.88
    contentWidth: eq.width
    badge: Icon {
        anchors.centerIn: parent
        visible: art.status !== Image.Ready
        code: 0xF075A // music
        font.pixelSize: 10
        color: Appearance.m3.surfaceVariantFg
    }

    // the cookie's texture
    Image {
        id: art
        width: root.badgeSize
        height: root.badgeSize
        visible: false
        source: Media.art
        sourceSize: Qt.size(48, 48)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    // ---- equalizer ⇄ pause sign ----
    Item {
        id: eq
        anchors.verticalCenter: parent.verticalCenter
        // a fixed slot, so the pause sign stays centred where the bars were
        width: 4 * 3 + 3 * 3
        height: 14
        Row {
            anchors.centerIn: parent
            spacing: 3
            Repeater {
                model: [0.6, 1, 0.45, 0.8]
                delegate: Rectangle {
                    id: bar
                    required property real modelData
                    required property int index
                    readonly property bool outer: index === 0 || index === 3
                    property real level: 0.3

                    anchors.verticalCenter: parent.verticalCenter
                    width: Media.playing || !outer ? 3 : 0
                    height: Math.max(3, 13 * level)
                    radius: 1.5
                    opacity: Media.playing || !outer ? 1 : 0
                    color: Media.playing ? Appearance.m3.primary : Appearance.m3.surfaceVariantFg
                    Behavior on color { ColorAnimation { duration: Motion.fade } }
                    Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    SequentialAnimation on level {
                        running: Media.playing
                        loops: Animation.Infinite
                        NumberAnimation { to: bar.modelData; duration: 260 + bar.index * 70; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.25; duration: 300 + bar.index * 55; easing.type: Easing.InOutSine }
                        onRunningChanged: if (!running) settle.restart()
                    }
                    // paused: the middle bars rise into the pause sign, the outer ones sink
                    NumberAnimation {
                        id: settle
                        target: bar
                        property: "level"
                        to: bar.outer ? 0.25 : 0.85
                        duration: 280
                        easing.type: Appearance.geist ? Easing.OutCubic : Easing.OutBack
                    }
                    Component.onCompleted: if (!Media.playing) settle.restart()
                }
            }
        }
    }
}
