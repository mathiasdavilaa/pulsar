import QtQuick
import QtQuick.Shapes
import Quickshell.Services.Mpris
import qs.config
import qs.components
import qs.services

// Media panel: the media pill grows into it when clicked. Same language as the
// pill: the album art cut to a big cookie, turning slowly like a record while it
// plays (it stops, dims and sits back when paused); a wavy progress line whose
// wave runs while playing and flattens on pause; a lit main button (a rounded
// square with ‖ while playing, a cookie with ▶ when paused); tonal round buttons
// for the rest. The player chip cycles players when there are several.
Item {
    id: root

    readonly property var player: Media.player
    readonly property int artSize: 148

    implicitWidth: 540
    implicitHeight: Math.max(artSize, info.implicitHeight)

    // ---- cover: the art on a cookie ----
    Item {
        id: cover
        width: root.artSize
        height: root.artSize
        anchors.verticalCenter: parent.verticalCenter

        Image {
            id: art
            width: cover.width
            height: cover.height
            visible: false // only the cookie's texture
            source: Media.art
            sourceSize: Qt.size(root.artSize * 2, root.artSize * 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Cookie {
            id: disc
            anchors.fill: parent
            waves: 9
            amplitude: 0.07
            fill: art.status === Image.Ready ? art : null
            color: Appearance.m3.surfaceContainerHigh
            opacity: Media.playing ? 1 : 0.6
            scale: Media.playing ? 1 : 0.94
            Behavior on opacity { NumberAnimation { duration: Motion.fade } }
            Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
            RotationAnimation on rotation {
                running: Media.playing && root.visible
                loops: Animation.Infinite
                from: disc.rotation
                to: disc.rotation + 360
                duration: 40000
            }
        }
        Icon {
            anchors.centerIn: parent
            visible: art.status !== Image.Ready
            code: 0xF075A // music
            font.pixelSize: 38
            color: Appearance.m3.outline
        }
    }

    Column {
        id: info
        anchors.left: cover.right
        anchors.leftMargin: 22
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        // ---- player chip + shuffle / loop ----
        Item {
            width: parent.width
            height: 28

            MouseArea {
                id: chip
                width: chipRow.implicitWidth + 22
                height: parent.height
                enabled: Media.players.length > 1
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: Media.cycle()
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: chip.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                    Behavior on color { ColorAnimation { duration: Motion.hover } }
                }
                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.player?.identity ?? ""
                        font.pixelSize: Appearance.font.small
                        font.weight: Font.Medium
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Media.players.length > 1
                        text: (Media.index + 1) + "/" + Media.players.length
                        color: Appearance.m3.outline
                        font.family: Appearance.font.mono
                        font.pixelSize: 11
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                RoundButton {
                    size: 28
                    code: 0xF049D // shuffle
                    visible: root.player?.shuffleSupported ?? false
                    lit: root.player?.shuffle ?? false
                    onClicked: root.player.shuffle = !root.player.shuffle
                }
                RoundButton {
                    size: 28
                    visible: root.player?.loopSupported ?? false
                    code: root.player?.loopState === MprisLoopState.Track ? 0xF0458 : 0xF0456 // repeat-once / repeat
                    lit: (root.player?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                    onClicked: {
                        const s = root.player.loopState;
                        root.player.loopState = s === MprisLoopState.None ? MprisLoopState.Playlist
                            : s === MprisLoopState.Playlist ? MprisLoopState.Track
                            : MprisLoopState.None;
                    }
                }
            }
        }

        // ---- track ----
        Column {
            width: parent.width
            spacing: 1
            StyledText {
                width: parent.width
                text: Media.title || "Nothing playing"
                elide: Text.ElideRight
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            StyledText {
                width: parent.width
                visible: text !== ""
                text: Media.artist
                elide: Text.ElideRight
                color: Appearance.m3.surfaceVariantFg
            }
        }

        // ---- wavy progress (click or drag to seek) ----
        Item {
            id: seek
            width: parent.width
            height: 34

            readonly property bool canSeek: (root.player?.canSeek ?? false) && Media.length > 0
            property real dragFrac: -1
            readonly property real shown: dragFrac >= 0 ? dragFrac : Media.progress
            readonly property real lineY: 9
            readonly property real playedW: Math.max(0, (width - 8) * shown)

            // the wave: runs while playing, flattens on pause
            property real amp: Media.playing ? 2.6 : 0
            property real phase: 0
            Behavior on amp { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
            NumberAnimation on phase {
                running: Media.playing && root.visible
                loops: Animation.Infinite
                from: 0
                to: Math.PI * 2
                duration: 1400
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                // played part
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Appearance.m3.primary
                    strokeWidth: 3
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathPolyline {
                        path: {
                            const pts = [];
                            const w = seek.playedW;
                            const lambda = 16;
                            for (let x = 0; x <= w; x += 2)
                                pts.push(Qt.point(x, seek.lineY + seek.amp * Math.sin(x / lambda * Math.PI * 2 - seek.phase)));
                            if (pts.length < 2)
                                pts.push(Qt.point(1, seek.lineY), Qt.point(2, seek.lineY));
                            return pts;
                        }
                    }
                }
            }
            // the rest of the track, flat
            Rectangle {
                x: seek.playedW + 8
                y: seek.lineY - height / 2
                width: Math.max(0, seek.width - x)
                height: 3
                radius: 1.5
                color: Appearance.m3.surfaceContainerHighest
            }
            // handle between them
            Rectangle {
                x: seek.playedW + 2
                y: seek.lineY - height / 2
                width: 4
                height: seekArea.pressed || seekArea.containsMouse ? 16 : 12
                radius: 2
                color: Appearance.m3.primary
                visible: seek.canSeek
                Behavior on height { Anim {} }
            }

            StyledText {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                text: Media.time(Media.length * seek.shown)
                color: Appearance.m3.outline
                font.family: Appearance.font.mono
                font.pixelSize: 10
            }
            StyledText {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                text: Media.time(Media.length)
                color: Appearance.m3.outline
                font.family: Appearance.font.mono
                font.pixelSize: 10
            }

            MouseArea {
                id: seekArea
                width: parent.width
                height: 20
                enabled: seek.canSeek
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                function frac(x) { return Math.max(0, Math.min(1, x / width)); }
                onPressed: mouse => seek.dragFrac = frac(mouse.x)
                onPositionChanged: mouse => { if (pressed) seek.dragFrac = frac(mouse.x); }
                onReleased: mouse => {
                    Media.seekTo(frac(mouse.x) * Media.length);
                    seek.dragFrac = -1;
                }
            }
        }

        // ---- transport ----
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12
            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF04AE // skip-previous
                onClicked: Media.previous()
            }
            // main: a lit rounded square with ‖ while playing, a lit cookie with ▶ paused
            MouseArea {
                id: main
                anchors.verticalCenter: parent.verticalCenter
                width: 52
                height: 52
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Media.toggle()

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: parent.height
                    radius: main.pressed ? 12 : 18
                    color: main.containsMouse ? Appearance.color.accentHover : Appearance.m3.primary
                    opacity: Media.playing ? 1 : 0
                    scale: Media.playing ? 1 : 0.8
                    Behavior on radius { Anim {} }
                    Behavior on opacity { NumberAnimation { duration: Motion.fade } }
                    Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
                }
                Cookie {
                    anchors.fill: parent
                    amplitude: 0.08
                    color: main.containsMouse ? Appearance.color.accentHover : Appearance.m3.primary
                    opacity: Media.playing ? 0 : 1
                    scale: Media.playing ? 0.8 : 1
                    rotation: Media.playing ? -30 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fade } }
                    Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
                    Behavior on rotation { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                }
                Icon {
                    anchors.centerIn: parent
                    code: Media.playing ? 0xF03E4 : 0xF040A // pause / play
                    font.pixelSize: 22
                    color: Appearance.m3.primaryFg
                }
            }
            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF04AD // skip-next
                onClicked: Media.next()
            }
        }
    }

    // tonal round button; `lit` fills it with the accent (shuffle / loop on)
    component RoundButton: MouseArea {
        id: rb
        property int code
        property bool lit: false
        property int size: 38

        width: size
        height: size
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: rb.lit ? Appearance.m3.primary
                : rb.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
        Icon {
            anchors.centerIn: parent
            code: rb.code
            font.pixelSize: rb.size > 30 ? 16 : 13
            color: rb.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
        }
    }
}
