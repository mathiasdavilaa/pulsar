import QtQuick
import Quickshell.Widgets
import Quickshell.Services.Mpris
import qs.config
import qs.components
import qs.services

// The music library on the notch (the "music" view; after Umbra's expanded player, in
// Pulsar's own language). Opened from the player's Lyrics / Up next / Library pills.
//  - top: back, then the tabs as pills: Up next, Lyrics, Playlists, For you, Search
//    (all but Lyrics need Spotify; Lyrics works for any player, from LRCLIB)
//  - the tab in a big card on the left; on the right the record: the cover on a big
//    cookie turning while it plays, the title, artist, album and ♥
//  - bottom: shuffle, previous, play, next, repeat, the wavy progress and the volume
// Playing from here (a track, a playlist) is Spotify Premium's (the API allows it to
// no one else); without it the rows only show.
Item {
    id: root

    required property string output
    property string tab: "lyrics"
    readonly property var player: Media.player
    readonly property bool spotify: Spotify.connected
    readonly property int sideW: 236
    readonly property int bodyH: 300

    implicitWidth: 840
    implicitHeight: col.implicitHeight

    readonly property var tabs: [
        { key: "queue", label: "Up next", code: 0xF0CB8, spotify: true },    // playlist-play
        { key: "lyrics", label: "Lyrics", code: 0xF036C, spotify: false },   // microphone
        { key: "playlists", label: "Playlists", code: 0xF075A, spotify: true }, // music
        { key: "foryou", label: "For you", code: 0xF0674, spotify: true },   // sparkles
        { key: "search", label: "Search", code: 0xF0349, spotify: true }     // magnify
    ].filter(t => !t.spotify || root.spotify)

    Binding {
        target: Lyrics
        property: "inLibrary"
        value: root.visible
    }
    // opened (again): on the tab asked for (the player's pills set it)
    function arrive() {
        tab = root.tabs.some(t => t.key === ShellState.musicTab) ? ShellState.musicTab : "lyrics";
        load();
    }
    Connections {
        target: ShellState
        function onMusicTabChanged() {
            if (ShellState.view === "music")
                root.arrive();
        }
        function onViewChanged() {
            if (ShellState.view === "music")
                root.arrive();
        }
        function onExpandedChanged() {
            if (ShellState.expanded === root.output && ShellState.view === "music")
                root.arrive();
        }
    }
    onTabChanged: if (visible) load()
    // each tab fetches what it shows when it's opened
    function load() {
        if (!spotify)
            return;
        if (tab === "queue")
            Spotify.refreshQueue();
        else if (tab === "playlists" && Spotify.playlists.length === 0)
            Spotify.refreshPlaylists();
        else if (tab === "foryou")
            Spotify.refreshForYou();
    }
    // the queue moves on with the song
    Connections {
        target: Media
        function onTitleChanged() {
            if (root.visible && root.tab === "queue")
                queueLater.restart();
        }
    }
    Timer {
        id: queueLater
        interval: 900
        onTriggered: Spotify.refreshQueue()
    }

    Column {
        id: col
        width: parent.width
        spacing: 12

        // ================= back and the tabs =================
        Row {
            spacing: 8
            BackButton {
                anchors.verticalCenter: parent.verticalCenter
                output: root.output
            }
            Repeater {
                model: root.tabs
                delegate: MouseArea {
                    id: tabPill
                    required property var modelData
                    readonly property bool current: root.tab === modelData.key
                    anchors.verticalCenter: parent.verticalCenter
                    width: tabRow.implicitWidth + 26
                    height: 34
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.tab = modelData.key
                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.round(height)
                        color: tabPill.current ? Appearance.m3.primary
                            : tabPill.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                        Behavior on color { ColorAnimation { duration: Motion.fade } }
                    }
                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 7
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            code: tabPill.modelData.code
                            font.pixelSize: 13
                            color: tabPill.current ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: tabPill.modelData.label
                            font.pixelSize: Appearance.font.small
                            font.weight: Font.Medium
                            color: tabPill.current ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
                        }
                    }
                }
            }
        }

        // ================= the tab, and the record =================
        Row {
            spacing: 12

            Rectangle {
                id: card
                width: col.width - root.sideW - 12
                height: root.bodyH
                radius: Appearance.corner(24)
                color: Appearance.m3.surfaceContainer
                // a fine border, as Geist draws its cards
                border.width: Appearance.geist ? 1 : 0
                border.color: Appearance.m3.outlineVariant
                clip: true

                Loader {
                    anchors.fill: parent
                    anchors.margins: 16
                    sourceComponent: root.tab === "lyrics" ? lyricsTab
                        : root.tab === "queue" ? queueTab
                        : root.tab === "playlists" ? playlistsTab
                        : root.tab === "search" ? searchTab
                        : forYouTab
                }
            }

            // the record: the cover on a big cookie, turning while it plays
            Rectangle {
                width: root.sideW
                height: root.bodyH
                radius: Appearance.corner(24)
                color: Appearance.m3.surfaceContainer
                // a fine border, as Geist draws its cards
                border.width: Appearance.geist ? 1 : 0
                border.color: Appearance.m3.outlineVariant

                Item {
                    id: bigCover
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 18
                    width: 160
                    height: 160
                    Image {
                        id: bigArt
                        anchors.fill: parent
                        visible: false
                        source: Media.art
                        sourceSize: Qt.size(320, 320)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Cookie {
                        id: bigDisc
                        anchors.fill: parent
                        squareInGeist: true
                        waves: 10
                        amplitude: 0.06
                        fill: bigArt.status === Image.Ready ? bigArt : null
                        color: Appearance.m3.surfaceContainerHigh
                        opacity: Media.playing ? 1 : 0.6
                        scale: Media.playing ? 1 : 0.94
                        Behavior on opacity { NumberAnimation { duration: Motion.fade } }
                        Behavior on scale { NumberAnimation { duration: 320; easing.type: Appearance.geist ? Easing.OutCubic : Easing.OutBack } }
                        RotationAnimation on rotation {
                            running: Media.playing && root.visible && !Appearance.geist
                            loops: Animation.Infinite
                            from: bigDisc.rotation
                            to: bigDisc.rotation + 360
                            duration: 40000
                        }
                    }
                    Icon {
                        anchors.centerIn: parent
                        visible: bigArt.status !== Image.Ready
                        code: 0xF075A
                        font.pixelSize: 44
                        color: Appearance.m3.outline
                    }
                }
                Column {
                    anchors.top: bigCover.bottom
                    anchors.topMargin: 16
                    x: 18
                    width: parent.width - 36 - (heart.visible ? heart.width + 8 : 0)
                    spacing: 2
                    StyledText {
                        width: parent.width
                        text: Media.title || "Nothing playing"
                        elide: Text.ElideRight
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                    StyledText {
                        width: parent.width
                        visible: text !== ""
                        text: Media.artist
                        elide: Text.ElideRight
                        color: Appearance.m3.surfaceVariantFg
                    }
                    StyledText {
                        width: parent.width
                        visible: text !== ""
                        text: Spotify.track?.album ?? (root.player?.trackAlbum ?? "")
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.small
                        color: Appearance.m3.outline
                    }
                }
                CircleButton {
                    id: heart
                    visible: Spotify.playingHere && Spotify.track !== null
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.top: bigCover.bottom
                    anchors.topMargin: 16
                    size: 32
                    code: Spotify.liked ? 0xF02D1 : 0xF02D5 // heart / heart-outline
                    lit: Spotify.liked
                    onClicked: Spotify.toggleLike()
                }
            }
        }

        // ================= the transport =================
        Rectangle {
            width: col.width
            height: 60
            radius: Appearance.corner(30)
            color: Appearance.m3.surfaceContainer
            // a fine border, as Geist draws its cards
            border.width: Appearance.geist ? 1 : 0
            border.color: Appearance.m3.outlineVariant

            Row {
                id: buttons
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                CircleButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.player?.shuffleSupported ?? false
                    size: 36
                    code: 0xF049D // shuffle
                    lit: root.player?.shuffle ?? false
                    onClicked: root.player.shuffle = !root.player.shuffle
                }
                CircleButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 36
                    code: 0xF04AE
                    onClicked: Media.previous()
                }
                CircleButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 44
                    lit: true
                    code: Media.playing ? 0xF03E4 : 0xF040A
                    onClicked: Media.toggle()
                }
                CircleButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 36
                    code: 0xF04AD
                    onClicked: Media.next()
                }
                CircleButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.player?.loopSupported ?? false
                    size: 36
                    code: root.player?.loopState === MprisLoopState.Track ? 0xF0458 : 0xF0456
                    lit: (root.player?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                    onClicked: {
                        const s = root.player.loopState;
                        root.player.loopState = s === MprisLoopState.None ? MprisLoopState.Playlist
                            : s === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None;
                    }
                }
            }
            WaveSeek {
                anchors.left: buttons.right
                anchors.leftMargin: 18
                anchors.right: volume.visible ? volume.left : parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 5
                progress: Media.progress
                length: Media.length
                playing: Media.playing
                canSeek: (root.player?.canSeek ?? false) && Media.length > 0
                running: root.visible
                onSeeked: s => Media.seekTo(s)
            }
            PillSlider {
                id: volume
                visible: root.player?.volumeSupported ?? false
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 150
                height: 36
                wheelMoves: true
                value: root.player?.volume ?? 0
                code: 0xF057E // volume-high
                onMoved: v => root.player.volume = v
            }
        }
    }

    // ================= the tabs =================

    // Lyrics: the song's lines, the one being sung lit and kept in the middle; a
    // click on a line jumps there
    Component {
        id: lyricsTab
        Item {
            StyledText {
                anchors.centerIn: parent
                visible: Lyrics.state !== "found"
                horizontalAlignment: Text.AlignHCenter
                text: Lyrics.state === "loading" ? "Looking for the lyrics…"
                    : Lyrics.state === "none" ? "No lyrics for this one"
                    : Lyrics.state === "error" ? "Couldn't reach LRCLIB"
                    : "Nothing playing"
                color: Appearance.m3.outline
            }
            ListView {
                id: lyricList
                anchors.fill: parent
                visible: Lyrics.state === "found"
                clip: true
                model: Lyrics.lines.length
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds
                // room above the first line and below the last, so either can sit in the middle
                header: Item { width: 1; height: lyricList.height / 2 - 18 }
                footer: Item { width: 1; height: lyricList.height / 2 - 18 }
                delegate: MouseArea {
                    id: lyr
                    required property int index
                    readonly property var l: Lyrics.lines[index] ?? { t: -1, text: "" }
                    readonly property bool now: index === Lyrics.index
                    readonly property bool past: Lyrics.synced && index < Lyrics.index
                    width: lyricList.width
                    height: lyrText.implicitHeight + 4
                    enabled: Lyrics.synced && l.t >= 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: Media.seekTo(l.t)
                    StyledText {
                        id: lyrText
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: lyr.l.text || "♪"
                        font.pixelSize: lyr.now ? 21 : 17
                        font.weight: lyr.now ? Font.Bold : Font.DemiBold
                        color: lyr.now ? Appearance.m3.primary : lyr.past ? Appearance.m3.outline : Appearance.m3.surfaceVariantFg
                        opacity: !Lyrics.synced || lyr.now ? 1 : 0.7
                        Behavior on font.pixelSize { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 220 } }
                    }
                }
                // keep the sung line in the middle, gliding there
                function follow() {
                    if (Lyrics.index < 0 || !Lyrics.synced)
                        return;
                    const item = itemAtIndex(Lyrics.index);
                    if (!item)
                        positionViewAtIndex(Lyrics.index, ListView.Center);
                    else
                        glide.to = Math.max(originY, Math.min(contentHeight - height + originY, item.y + item.height / 2 - height / 2));
                    glide.restart();
                }
                NumberAnimation on contentY {
                    id: glide
                    running: false
                    duration: 420
                    easing.type: Easing.OutCubic
                }
                Connections {
                    target: Lyrics
                    function onIndexChanged() { lyricList.follow(); }
                }
                Component.onCompleted: Qt.callLater(follow)
            }
        }
    }

    // Up next: Spotify's queue; a click plays that song
    Component {
        id: queueTab
        Item {
            StyledText {
                anchors.centerIn: parent
                visible: Spotify.queue.length === 0
                text: Spotify.playingHere ? "Nothing queued" : "Play something on Spotify to see what's next"
                color: Appearance.m3.outline
            }
            ListView {
                anchors.fill: parent
                clip: true
                spacing: 4
                model: Spotify.queue
                boundsBehavior: Flickable.StopAtBounds
                delegate: TrackRow {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    track: modelData
                    number: index + 1
                }
            }
        }
    }

    // Playlists: Liked Songs and yours, as covers; a click plays one
    Component {
        id: playlistsTab
        GridView {
            id: grid
            clip: true
            cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 132)))
            cellHeight: 168
            model: Spotify.playlists
            boundsBehavior: Flickable.StopAtBounds
            delegate: MouseArea {
                id: pl
                required property var modelData
                width: grid.cellWidth
                height: grid.cellHeight
                hoverEnabled: true
                cursorShape: Spotify.premium ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (Spotify.premium) Spotify.play("", modelData.uri)
                ClippingRectangle {
                    id: plCover
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: grid.cellWidth - 16
                    height: width
                    radius: Appearance.corner(18)
                    color: Appearance.m3.surfaceContainerHigh
                    scale: pl.containsMouse ? 1.04 : 1
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Image {
                        anchors.fill: parent
                        visible: !pl.modelData.liked
                        source: pl.modelData.image
                        sourceSize: Qt.size(240, 240)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // Liked Songs: a heart on a lit cookie
                    Cookie {
                        visible: pl.modelData.liked === true
                        anchors.centerIn: parent
                        width: parent.width * 0.62
                        height: width
                        color: Appearance.m3.primary
                        Icon {
                            anchors.centerIn: parent
                            code: 0xF02D1
                            font.pixelSize: 26
                            color: Appearance.m3.primaryFg
                        }
                    }
                }
                StyledText {
                    anchors.top: plCover.bottom
                    anchors.topMargin: 6
                    x: 8
                    width: parent.width - 16
                    text: pl.modelData.name
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.small
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    // For you: what you've had on repeat lately, your artists, and what you played
    Component {
        id: forYouTab
        Flickable {
            clip: true
            contentHeight: fy.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: fy
                width: parent.width
                spacing: 10
                Caps { text: "On repeat lately" }
                ListView {
                    width: parent.width
                    height: 150
                    orientation: ListView.Horizontal
                    spacing: 12
                    clip: true
                    model: Spotify.topTracks
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: CoverCard {
                        required property var modelData
                        item: modelData
                        onPicked: Spotify.play(modelData.uri)
                    }
                }
                Caps { text: "Your artists" }
                ListView {
                    width: parent.width
                    height: 92
                    orientation: ListView.Horizontal
                    spacing: 14
                    clip: true
                    model: Spotify.topArtists
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: MouseArea {
                        id: ar
                        required property var modelData
                        width: 68
                        height: 92
                        hoverEnabled: true
                        cursorShape: Spotify.premium ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (Spotify.premium) Spotify.play("", modelData.uri)
                        Image {
                            id: arImg
                            visible: false
                            width: 64
                            height: 64
                            source: ar.modelData.image
                            sourceSize: Qt.size(128, 128)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        // the artist on a cookie: Pulsar's portrait
                        Cookie {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 64
                            height: 64
                            amplitude: 0.08
                            fill: arImg.status === Image.Ready ? arImg : null
                            color: Appearance.m3.surfaceContainerHigh
                            scale: ar.containsMouse ? 1.06 : 1
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }
                        StyledText {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: ar.modelData.name
                            elide: Text.ElideRight
                            font.pixelSize: 11
                        }
                    }
                }
                Caps { text: "Played recently" }
                Repeater {
                    model: Spotify.recent.slice(0, 12)
                    delegate: TrackRow {
                        required property var modelData
                        width: fy.width
                        track: modelData
                    }
                }
            }
        }
    }

    // Search: songs on Spotify; a click plays one, + puts it next in the queue
    Component {
        id: searchTab
        Item {
            Rectangle {
                id: box
                width: parent.width
                height: 40
                radius: Appearance.corner(20)
                color: Appearance.m3.surfaceContainerHigh
                border.width: query.activeFocus ? 1 : 0
                border.color: Appearance.m3.outline
                Icon {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    code: 0xF0349
                    font.pixelSize: 15
                    color: Appearance.m3.outline
                }
                TextInput {
                    id: query
                    anchors.fill: parent
                    anchors.leftMargin: 38
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    text: Spotify.searched
                    color: Appearance.m3.surfaceFg
                    font.family: Appearance.font.family
                    font.pixelSize: 14
                    selectionColor: Appearance.m3.primary
                    selectedTextColor: Appearance.m3.primaryFg
                    clip: true
                    focus: true
                    onTextEdited: typing.restart()
                    onAccepted: Spotify.search(text)
                    Keys.onEscapePressed: event => { event.accepted = false; }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: query.text === ""
                        text: "Songs, artists…"
                        color: Appearance.m3.outline
                        font: query.font
                    }
                    Timer {
                        id: typing
                        interval: 450
                        onTriggered: Spotify.search(query.text)
                    }
                    Component.onCompleted: forceActiveFocus()
                }
            }
            ListView {
                anchors.top: box.bottom
                anchors.topMargin: 10
                anchors.bottom: parent.bottom
                width: parent.width
                clip: true
                spacing: 4
                model: Spotify.results
                boundsBehavior: Flickable.StopAtBounds
                delegate: TrackRow {
                    required property var modelData
                    width: ListView.view.width
                    track: modelData
                    queueable: true
                }
            }
        }
    }

    // a song as a row: the cover, the name over the artists, the length; a click plays
    // it (Premium), + puts it next in the queue
    component TrackRow: MouseArea {
        id: tr
        property var track
        property int number: 0
        property bool queueable: false
        height: 48
        hoverEnabled: true
        cursorShape: Spotify.premium ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (Spotify.premium) Spotify.play(track.uri)
        Rectangle {
            anchors.fill: parent
            radius: Appearance.round(height)
            color: tr.containsMouse ? Appearance.m3.surfaceContainerHigh : "transparent"
            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }
        ClippingRectangle {
            id: trArt
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 36
            height: 36
            radius: Appearance.corner(18) // concentric with the row's round end
            color: Appearance.m3.surfaceContainerHighest
            Image {
                anchors.fill: parent
                source: tr.track?.image ?? ""
                sourceSize: Qt.size(72, 72)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Column {
            anchors.left: trArt.right
            anchors.leftMargin: 12
            anchors.right: trEnd.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            StyledText {
                width: parent.width
                text: tr.track?.name ?? ""
                elide: Text.ElideRight
                font.weight: Font.Medium
            }
            StyledText {
                width: parent.width
                text: tr.track?.artists ?? ""
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.small
                color: Appearance.m3.surfaceVariantFg
            }
        }
        Row {
            id: trEnd
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: {
                    const s = Math.round(tr.track?.duration ?? 0);
                    return Math.floor(s / 60) + ":" + (s % 60 < 10 ? "0" : "") + s % 60;
                }
                font.family: Appearance.font.mono
                font.pixelSize: 11
                color: Appearance.m3.outline
            }
            CircleButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: tr.queueable && Spotify.premium && tr.containsMouse
                size: 28
                code: 0xF0415 // plus
                onClicked: Spotify.addToQueue(tr.track.uri)
            }
        }
    }

    // a song as a cover card (For you)
    component CoverCard: MouseArea {
        id: cc
        property var item
        signal picked
        width: 112
        height: 150
        hoverEnabled: true
        cursorShape: Spotify.premium ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (Spotify.premium) picked()
        ClippingRectangle {
            id: ccArt
            width: 112
            height: 112
            radius: Appearance.corner(18)
            color: Appearance.m3.surfaceContainerHigh
            scale: cc.containsMouse ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Image {
                anchors.fill: parent
                source: cc.item?.image ?? ""
                sourceSize: Qt.size(224, 224)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        StyledText {
            anchors.top: ccArt.bottom
            anchors.topMargin: 6
            width: parent.width
            text: cc.item?.name ?? ""
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.small
            font.weight: Font.DemiBold
        }
        StyledText {
            anchors.top: ccArt.bottom
            anchors.topMargin: 22
            width: parent.width
            text: cc.item?.artists ?? ""
            elide: Text.ElideRight
            font.pixelSize: 11
            color: Appearance.m3.surfaceVariantFg
        }
    }
}
