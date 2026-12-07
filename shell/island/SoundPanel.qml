import QtQuick
import Quickshell.Services.Pipewire
import qs.config
import qs.components
import qs.services

// Sound panel: the volume as a big figure and a draggable bar, mute, and the
// output devices (click one to make it the default).
Item {
    id: root

    required property string output

    readonly property var sinks: (Pipewire.nodes?.values ?? []).filter(n => n.isSink && !n.isStream && n.audio)

    implicitWidth: 460
    implicitHeight: col.implicitHeight

    PwObjectTracker {
        objects: root.sinks
    }

    Column {
        id: col
        width: parent.width
        spacing: 16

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

        // volume: drag or scroll anywhere on the strip
        MouseArea {
            width: parent.width
            height: 20
            enabled: Audio.ready
            cursorShape: Qt.PointingHandCursor
            function set(x) { Audio.setVolume(x / width); }
            onPressed: mouse => set(mouse.x)
            onPositionChanged: mouse => { if (pressed) set(mouse.x); }
            onWheel: wheel => Audio.setVolume(Audio.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
            Meter {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                implicitHeight: 8
                value: Audio.muted ? 0 : Audio.volume
            }
        }

        Row {
            width: parent.width
            StyledText {
                width: parent.width - mute.width
                anchors.verticalCenter: parent.verticalCenter
                text: "Mute"
                color: Appearance.m3.surfaceVariantFg
            }
            Toggle {
                id: mute
                checked: Audio.muted
                onToggled: Audio.toggleMute()
            }
        }

        Rule { width: parent.width }

        Caps { text: "Output" }

        Column {
            width: parent.width
            spacing: 4
            Repeater {
                model: root.sinks
                delegate: MouseArea {
                    id: sinkRow
                    required property var modelData
                    readonly property bool current: modelData === Pipewire.defaultAudioSink
                    width: parent.width
                    height: 38
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Pipewire.preferredDefaultAudioSink = modelData

                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        color: sinkRow.current ? Appearance.m3.surfaceContainerHighest
                            : sinkRow.containsMouse ? Appearance.tracing.mantle : "transparent"
                    }
                    Icon {
                        id: sinkIcon
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        code: 0xF04C3 // speaker
                        font.pixelSize: 14
                        color: sinkRow.current ? Appearance.m3.surfaceFg : Appearance.m3.outline
                    }
                    StyledText {
                        anchors.left: sinkIcon.right
                        anchors.leftMargin: 10
                        anchors.right: check.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: sinkRow.modelData.description || sinkRow.modelData.nickname || sinkRow.modelData.name
                        elide: Text.ElideRight
                        color: sinkRow.current ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
                    }
                    Icon {
                        id: check
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        visible: sinkRow.current
                        code: 0xF012C // check
                        font.pixelSize: 14
                    }
                }
            }
        }
    }
}
