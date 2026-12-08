import QtQuick
import QtQuick.Shapes
import qs.config

// The media progress line, one of Pulsar's marks: the part played is a wave that runs
// while the music plays and flattens when it pauses, the rest a flat line, a thin
// handle between them. Click or drag to seek (`seeked(seconds)`); the time gone at
// the start and the time left at the end, under it (`times`).
Item {
    id: seek

    property real progress: 0      // 0..1
    property real length: 0        // seconds
    property bool playing: false
    property bool canSeek: false
    property bool times: true
    property bool running: visible // the wave moves only while shown
    signal seeked(real seconds)

    implicitHeight: times ? 30 : 18

    property real dragFrac: -1
    readonly property real shown: dragFrac >= 0 ? dragFrac : Math.max(0, Math.min(1, progress))
    readonly property real lineY: 9
    readonly property real playedW: Math.max(0, (width - 8) * shown)

    // (Geist: a plain straight bar, no wave)
    property real amp: playing && !Appearance.geist ? 2.6 : 0
    property real phase: 0
    Behavior on amp { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
    NumberAnimation on phase {
        running: seek.playing && seek.running && !Appearance.geist
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: 1400
    }

    function time(s) {
        s = Math.max(0, Math.floor(s));
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60;
        return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (sec < 10 ? "0" : "") + sec;
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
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
                    for (let x = 0; x <= w; x += 2)
                        pts.push(Qt.point(x, seek.lineY + seek.amp * Math.sin(x / 16 * Math.PI * 2 - seek.phase)));
                    if (pts.length < 2)
                        pts.push(Qt.point(1, seek.lineY), Qt.point(2, seek.lineY));
                    return pts;
                }
            }
        }
    }
    Rectangle {
        x: seek.playedW + 8
        y: seek.lineY - height / 2
        width: Math.max(0, seek.width - x)
        height: 3
        radius: 1.5
        color: Appearance.m3.surfaceContainerHighest
    }
    Rectangle {
        x: seek.playedW + 2
        y: seek.lineY - height / 2
        width: 4
        height: area.pressed || area.containsMouse ? 16 : 12
        radius: 2
        color: Appearance.m3.primary
        visible: seek.canSeek
        Behavior on height { Anim {} }
    }
    StyledText {
        visible: seek.times
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        text: seek.time(seek.length * seek.shown)
        color: Appearance.m3.outline
        font.family: Appearance.font.mono
        font.pixelSize: 10
    }
    StyledText {
        visible: seek.times && seek.length > 0
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        text: "−" + seek.time(seek.length * (1 - seek.shown))
        color: Appearance.m3.outline
        font.family: Appearance.font.mono
        font.pixelSize: 10
    }
    MouseArea {
        id: area
        width: parent.width
        height: 20
        enabled: seek.canSeek
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        function frac(x) { return Math.max(0, Math.min(1, x / width)); }
        onPressed: mouse => seek.dragFrac = frac(mouse.x)
        onPositionChanged: mouse => { if (pressed) seek.dragFrac = frac(mouse.x); }
        onReleased: mouse => {
            seek.seeked(frac(mouse.x) * seek.length);
            seek.dragFrac = -1;
        }
    }
}
