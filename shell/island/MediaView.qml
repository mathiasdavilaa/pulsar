import QtQuick
import QtQuick.Shapes
import Quickshell.Services.Mpris
import qs.config
import qs.components
import qs.services

// The player: the media pill grows into it when clicked (the layout after Umbra's
// now-playing card, in Pulsar's own language).
//  - top: the album art on a cookie turning like a record while it plays (it stops,
//    dims and sits back when paused); the title and artist; the transport at the
//    end (a lit main button: a rounded square with ‖ playing, a cookie with ▶ paused)
//  - middle: the wavy progress line (the wave runs while playing, flattens on pause;
//    click or drag to seek), the time gone at the start and the time left at the end
//  - the line being sung, when the song has synced lyrics (LRCLIB), fading in turn
//  - bottom: the player (a chip that cycles players when there are several), and the
//    way into the library on the notch: ♥ (the Spotify track: in your library or not),
//    Lyrics, Up next and Library pills
Item {
    id: root

    property string output: ""
    readonly property var player: Media.player
    readonly property bool spotify: Spotify.connected && Spotify.playingHere
    readonly property int artSize: 68

    implicitWidth: 500
    implicitHeight: col.implicitHeight

    // the line being sung: only looked up while this shows
    Binding {
        target: Lyrics
        property: "inPlayer"
        value: root.visible
    }

    // opens the library on the notch, on one of its tabs
    function openLibrary(tab) {
        ShellState.musicTab = tab;
        ShellState.open(root.output, "music");
    }

    Column {
        id: col
        width: parent.width
        spacing: 12

        // ================= the track and the transport =================
        Item {
            width: parent.width
            height: root.artSize

            // the cover: the art on a cookie, a record turning
            Item {
                id: cover
                width: root.artSize
                height: root.artSize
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
                    squareInGeist: true
                    amplitude: 0.07
                    fill: art.status === Image.Ready ? art : null
                    color: Appearance.m3.surfaceContainerHigh
                    opacity: Media.playing ? 1 : 0.6
                    scale: Media.playing ? 1 : 0.92
                    Behavior on opacity { NumberAnimation { duration: Motion.fade } }
                    Behavior on scale { NumberAnimation { duration: 320; easing.type: Appearance.geist ? Easing.OutCubic : Easing.OutBack } }
                    RotationAnimation on rotation {
                        running: Media.playing && root.visible && !Appearance.geist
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
                    font.pixelSize: 24
                    color: Appearance.m3.outline
                }
            }

            Column {
                anchors.left: cover.right
                anchors.leftMargin: 14
                anchors.right: transport.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    width: parent.width
                    text: Media.title || "Nothing playing"
                    elide: Text.ElideRight
                    font.pixelSize: 17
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

            Row {
                id: transport
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                RoundButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 34
                    code: 0xF04AE // skip-previous
                    onClicked: Media.previous()
                }
                // main: a lit rounded square with ‖ while playing, a lit cookie with ▶ paused
                MouseArea {
                    id: main
                    anchors.verticalCenter: parent.verticalCenter
                    width: 46
                    height: 46
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Media.toggle()
                    Rectangle {
                        anchors.fill: parent
                        radius: main.pressed ? 11 : 16
                        color: main.containsMouse ? Appearance.color.accentHover : Appearance.m3.primary
                        opacity: Media.playing ? 1 : 0
                        scale: Media.playing ? 1 : 0.8
                        Behavior on radius { Anim {} }
                        Behavior on opacity { NumberAnimation { duration: Motion.fade } }
                        Behavior on scale { NumberAnimation { duration: 280; easing.type: Appearance.geist ? Easing.OutCubic : Easing.OutBack } }
                    }
                    Cookie {
                        anchors.fill: parent
                        amplitude: 0.08
                        color: main.containsMouse ? Appearance.color.accentHover : Appearance.m3.primary
                        opacity: Media.playing ? 0 : 1
                        scale: Media.playing ? 0.8 : 1
                        rotation: Media.playing ? -30 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fade } }
                        Behavior on scale { NumberAnimation { duration: 280; easing.type: Appearance.geist ? Easing.OutCubic : Easing.OutBack } }
                        Behavior on rotation { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                    }
                    Icon {
                        anchors.centerIn: parent
                        code: Media.playing ? 0xF03E4 : 0xF040A // pause / play
                        font.pixelSize: 20
                        color: Appearance.m3.primaryFg
                    }
                }
                RoundButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 34
                    code: 0xF04AD // skip-next
                    onClicked: Media.next()
                }
            }
        }

        // ================= the wavy progress, gone / left =================
        WaveSeek {
            width: parent.width
            progress: Media.progress
            length: Media.length
            playing: Media.playing
            canSeek: (root.player?.canSeek ?? false) && Media.length > 0
            running: root.visible
            onSeeked: s => Media.seekTo(s)
        }

        // ================= the line being sung =================
        Item {
            id: sung
            width: parent.width
            height: Lyrics.synced ? 20 : 0
            visible: height > 0
            clip: true
            Behavior on height { Anim {} }
            property string shownLine: Lyrics.current
            Connections {
                target: Lyrics
                function onCurrentChanged() { swap.restart(); }
            }
            SequentialAnimation {
                id: swap
                NumberAnimation { target: line; property: "opacity"; to: 0; duration: 120 }
                ScriptAction { script: sung.shownLine = Lyrics.current }
                NumberAnimation { target: line; property: "opacity"; to: 1; duration: 220 }
            }
            StyledText {
                id: line
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, parent.width)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: sung.shownLine !== "" ? sung.shownLine : "♪"
                font.pixelSize: Appearance.font.small + 1
                font.weight: Font.Medium
                color: Appearance.m3.surfaceVariantFg
            }
        }

        // ================= the player, and the way into the library =================
        Item {
            width: parent.width
            height: 30

            MouseArea {
                id: chip
                anchors.verticalCenter: parent.verticalCenter
                width: chipRow.implicitWidth + 22
                height: 28
                enabled: Media.players.length > 1
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: Media.cycle()
                Rectangle {
                    anchors.fill: parent
                    radius: Appearance.round(height)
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
                // ♥: the Spotify track in your library
                RoundButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.spotify && Spotify.track !== null
                    size: 28
                    code: Spotify.liked ? 0xF02D1 : 0xF02D5 // heart / heart-outline
                    lit: Spotify.liked
                    onClicked: Spotify.toggleLike()
                }
                TextPill {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Lyrics"
                    onClicked: root.openLibrary("lyrics")
                }
                TextPill {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.spotify
                    text: "Up next"
                    onClicked: root.openLibrary("queue")
                }
                TextPill {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Spotify.connected
                    text: "Library"
                    onClicked: root.openLibrary("foryou")
                }
            }
        }
    }

    // tonal round button; `lit` fills it with the accent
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
            radius: Appearance.round(width)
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
