import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services

// Sound panel, in the control center's look: the volume on the big lit slider (with
// a round mute button), two tiles (the output device, which opens the list of
// outputs, and the microphone, lit while it's live: a click mutes it), and the mixer:
// every app playing sound on its own slider (its icon mutes it).
Item {
    id: root

    required property string output

    readonly property var nodes: Pipewire.nodes?.values ?? []
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream && n.audio)
    // apps playing sound: playback streams (Quickshell marks those isSink, as audio flows
    // into them from the app; isSink false is an app recording, e.g. a call's microphone)
    readonly property var streams: nodes.filter(n => n.isStream && n.isSink && n.audio)
    // microphones (sources), and the apps recording from one
    readonly property var sources: nodes.filter(n => !n.isSink && !n.isStream && n.audio)
    readonly property var recorders: nodes.filter(n => n.isStream && !n.isSink && n.audio)
    // the Output or the Microphone tile open (one at a time): "" | "output" | "input"
    property string open: ""
    readonly property bool outputsOpen: open === "output"
    readonly property bool inputsOpen: open === "input"
    readonly property int mixerRows: 5 // more apps than this scroll

    readonly property int gap: 8
    implicitWidth: 460
    implicitHeight: col.implicitHeight

    onVisibleChanged: if (!visible) open = ""

    PwObjectTracker {
        objects: root.sinks.concat(root.streams, root.sources, root.recorders)
    }

    // a stream's app: its desktop entry when one can be found (its proper name and icon)
    function appEntry(n) {
        Apps.revision; // (entries load asynchronously)
        const p = n.properties ?? {};
        return Apps.guess(p["application.icon-name"]) ?? Apps.guess(p["application.process.binary"]) ?? Apps.guess(p["application.name"]);
    }
    function appName(n) {
        const p = n.properties ?? {};
        return appEntry(n)?.name || p["application.name"] || n.description || n.name || "Unknown";
    }
    function appIcon(n) {
        const p = n.properties ?? {};
        return appEntry(n)?.id || p["application.icon-name"] || p["application.process.binary"] || p["application.name"] || "";
    }
    function sinkName(n) {
        return n ? (n.description || n.nickname || n.name) : "No output";
    }
    function sourceName(n) {
        return n ? (n.description || n.nickname || n.name) : "No microphone";
    }

    Column {
        id: col
        width: parent.width
        spacing: 12

        PanelHeader {
            width: parent.width
            back: true
            output: root.output
            code: Audio.icon
            title: "Sound"
            subtitle: Audio.muted ? "Quiet room" : Audio.volume > 0.7 ? "Turned up" : Audio.volume > 0.3 ? "Playing along" : "Barely there"

            StyledText {
                text: Audio.muted ? "--" : Math.round(Audio.volume * 100) + "%"
                font.family: Appearance.font.mono
                font.pixelSize: 32
                font.weight: Font.DemiBold
                color: Audio.muted ? Appearance.m3.outline : Appearance.m3.surfaceFg
            }
        }

        // ---- the volume: a round mute button and the big slider ----
        Row {
            width: parent.width
            spacing: root.gap
            RoundButton {
                size: 44
                code: Audio.muted ? 0xF075F : 0xF057E // volume-off / volume-high
                lit: Audio.muted
                onClicked: Audio.toggleMute()
            }
            PillSlider {
                width: parent.width - 44 - root.gap
                height: 44
                enabled: Audio.ready
                value: Audio.muted ? 0 : Audio.volume
                dim: Audio.muted
                code: Audio.icon
                label: Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%"
                onMoved: v => Audio.setVolume(v)
            }
        }

        // ---- output and microphone ----
        Row {
            width: parent.width
            spacing: root.gap
            Tile {
                width: (parent.width - root.gap) / 2
                code: 0xF04C3 // speaker
                title: "Output"
                subtitle: root.sinkName(Pipewire.defaultAudioSink)
                lit: root.outputsOpen
                chevron: true
                onClicked: root.open = root.outputsOpen ? "" : "output"
            }
            Tile {
                width: (parent.width - root.gap) / 2
                code: Audio.micMuted ? 0xF036D : 0xF036C // microphone-off / microphone
                title: "Microphone"
                subtitle: !Audio.micReady ? "None" : (Audio.micMuted ? "Muted" : Math.round(Audio.micVolume * 100) + "%")
                    + (root.recorders.length > 0 ? " · in use" : "")
                lit: root.inputsOpen
                chevron: true
                onClicked: root.open = root.inputsOpen ? "" : "input"
            }
        }

        // ---- the outputs, when the Output tile is open ----
        DeviceList {
            visible: root.outputsOpen
            model: root.sinks
            current: Pipewire.defaultAudioSink
            name: n => root.sinkName(n)
            onPicked: n => Pipewire.preferredDefaultAudioSink = n
        }

        // ---- the microphone, when its tile is open: mute, level, which one, who's using it ----
        Row {
            visible: root.inputsOpen
            width: parent.width
            spacing: root.gap
            RoundButton {
                size: 44
                code: Audio.micMuted ? 0xF036D : 0xF036C // microphone-off / microphone
                lit: Audio.micMuted
                onClicked: Audio.toggleMicMute()
            }
            PillSlider {
                width: parent.width - 44 - root.gap
                height: 44
                enabled: Audio.micReady
                value: Audio.micMuted ? 0 : Audio.micVolume
                dim: Audio.micMuted
                code: Audio.micMuted ? 0xF036D : 0xF036C
                label: Audio.micMuted ? "Muted" : Math.round(Audio.micVolume * 100) + "%"
                onMoved: v => Audio.setMicVolume(v)
            }
        }
        DeviceList {
            visible: root.inputsOpen && root.sources.length > 1
            model: root.sources
            current: Pipewire.defaultAudioSource
            name: n => root.sourceName(n)
            onPicked: n => Pipewire.preferredDefaultAudioSource = n
        }
        Flow {
            visible: root.inputsOpen && root.recorders.length > 0
            width: parent.width
            spacing: 6
            Caps {
                height: 28
                verticalAlignment: Text.AlignVCenter
                text: "In use by"
                rightPadding: 4
            }
            Repeater {
                model: root.recorders
                delegate: Rectangle {
                    id: rec
                    required property var modelData
                    width: recRow.implicitWidth + 16
                    height: 28
                    radius: height / 2
                    color: Appearance.m3.surfaceContainerHigh
                    Row {
                        id: recRow
                        anchors.centerIn: parent
                        spacing: 6
                        AppIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            appId: root.appIcon(rec.modelData)
                            size: 16
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.appName(rec.modelData)
                            font.pixelSize: Appearance.font.small
                        }
                    }
                }
            }
        }

        // ---- the mixer ----
        Caps { text: root.streams.length > 0 ? "Apps" : "Apps · nothing is playing" }

        // (more than `mixerRows` apps scroll)
        Flickable {
            width: parent.width
            height: Math.min(mixCol.implicitHeight, root.mixerRows * (40 + root.gap) - root.gap)
            contentHeight: mixCol.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Column {
                id: mixCol
                width: parent.width
                spacing: root.gap
                Repeater {
                    model: root.streams
                    delegate: Row {
                        id: app
                        required property var modelData
                        readonly property var a: modelData.audio
                        readonly property bool muted: a?.muted ?? false
                        readonly property string what: modelData.properties?.["media.name"] ?? ""
                        width: parent.width
                        spacing: root.gap
    
                        // the app's icon in a circle: a click mutes it
                        MouseArea {
                            id: appBtn
                            width: 40
                            height: 40
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (app.a) app.a.muted = !app.a.muted
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: appBtn.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                            }
                            AppIcon {
                                anchors.centerIn: parent
                                appId: root.appIcon(app.modelData)
                                size: 22
                                opacity: app.muted ? 0.35 : 1
                            }
                            Icon {
                                visible: app.muted
                                anchors.centerIn: parent
                                code: 0xF075F // volume-off
                                font.pixelSize: 16
                            }
                        }
                        PillSlider {
                            width: parent.width - 40 - root.gap
                            height: 40
                            value: app.muted ? 0 : (app.a?.volume ?? 0)
                            dim: app.muted
                            // two streams of one app (two videos in a browser): say what each plays
                            readonly property bool twin: root.streams.filter(o => root.appName(o) === root.appName(app.modelData)).length > 1
                            title: twin && app.what ? app.what : root.appName(app.modelData)
                            label: app.muted ? "Muted" : Math.round((app.a?.volume ?? 0) * 100) + "%"
                            onMoved: v => {
                                if (!app.a)
                                    return;
                                app.a.muted = false;
                                app.a.volume = v;
                            }
                        }
                    }
                }
            }
        }
    }

    // a list of devices as pills; the current one checked, a click picks one
    component DeviceList: Column {
        id: dl
        property var model: []
        property var current: null
        property var name: n => ""
        signal picked(var n)
        width: parent.width
        spacing: 4
        Repeater {
            model: dl.model
            delegate: MouseArea {
                id: devRow
                required property var modelData
                readonly property bool current: modelData === dl.current
                width: dl.width
                height: 40
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dl.picked(modelData)
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: devRow.current ? Appearance.m3.surfaceContainerHighest
                        : devRow.containsMouse ? Appearance.m3.surfaceContainerHigh : Appearance.m3.surfaceContainer
                }
                StyledText {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.right: devCheck.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: dl.name(devRow.modelData)
                    elide: Text.ElideRight
                    color: devRow.current ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
                }
                Icon {
                    id: devCheck
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    visible: devRow.current
                    code: 0xF012C // check
                    font.pixelSize: 14
                }
            }
        }
    }

    // a round tonal button (lit: the accent)
    component RoundButton: MouseArea {
        id: rb
        property int size: 40
        property int code
        property bool lit: false
        width: size
        height: size
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: rb.lit ? Appearance.m3.primary : rb.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
        Icon {
            anchors.centerIn: parent
            code: rb.code
            font.pixelSize: Math.round(rb.size * 0.4)
            color: rb.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
        }
    }

    // a tile like the control center's: an icon in a circle concentric with the
    // tile's round end, a title over a subtitle; lit in the accent when on
    component Tile: MouseArea {
        id: t
        property int code
        property string title
        property string subtitle
        property bool lit: false
        property bool chevron: false
        height: 56
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: t.lit ? Appearance.m3.primary : t.containsMouse ? Appearance.m3.surfaceContainerHigh : Appearance.m3.surfaceContainer
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
        Rectangle {
            id: badge
            x: (t.height - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: 40
            radius: 20
            color: t.lit ? Qt.alpha(Appearance.m3.primaryFg, 0.12) : Appearance.m3.surfaceContainerHighest
            Icon {
                anchors.centerIn: parent
                code: t.code
                font.pixelSize: 17
                color: t.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
            }
        }
        Column {
            anchors.left: badge.right
            anchors.leftMargin: 10
            anchors.right: arrow.visible ? arrow.left : parent.right
            anchors.rightMargin: arrow.visible ? 4 : 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            StyledText {
                width: parent.width
                text: t.title
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                color: t.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
            }
            StyledText {
                width: parent.width
                text: t.subtitle
                font.pixelSize: Appearance.font.small
                elide: Text.ElideRight
                color: t.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg
                opacity: t.lit ? 0.75 : 1
            }
        }
        Icon {
            id: arrow
            visible: t.chevron
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            code: 0xF0142 // chevron-right
            rotation: t.lit ? 90 : 0
            font.pixelSize: 16
            color: t.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg
            Behavior on rotation { Anim {} }
        }
    }
}
