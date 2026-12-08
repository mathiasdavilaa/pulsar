import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

// The shell draws the wallpaper itself, with no external daemon.
// A new one sweeps in from the left behind a wave (Settings.wallpaperTransition "wave":
// the new picture masked by a wavy edge running across the screen), or crossfades with a
// slight scale settle ("fade"), or just appears (Settings.wallpaperFade off). A double-click on the bare desktop
// opens the wallpaper picker on that monitor.
PanelWindow {
    id: win

    required property ShellScreen modelData

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Appearance.color.surface

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "shell-wallpaper"

    readonly property string source: Wallpapers.current
    readonly property bool video: Wallpapers.isVideo(source)
    property Image front: imgA
    readonly property Image back: front === imgA ? imgB : imgA

    // a video plays over the images (VideoLayer); its still sits beneath meanwhile
    onSourceChanged: load()
    Component.onCompleted: load()

    function load() {
        const img = video ? Wallpapers.currentStill : source;
        if (!img || front.path === img)
            return;
        back.path = img;
        back.source = Wallpapers.toUrl(img);
        if (back.status === Image.Ready)
            reveal();
    }

    // how a new one comes in: "wave", "fade" or "none" (and the first one, at start, just shows)
    readonly property string transition: Motion.reduceMotion || !Settings.wallpaperFade ? "none" : Settings.wallpaperTransition
    property bool shownOnce: false
    function reveal() {
        const incoming = back;
        incoming.z = 1;
        front.z = 0;
        front = incoming;
        if (transition === "wave" && shownOnce) {
            enter.stop();
            front.opacity = 1;
            front.scale = 1;
            wave = 0;
            sweep.restart();
        } else {
            sweep.stop();
            wave = 1;
            if (!shownOnce) {
                front.opacity = 1;
                front.scale = 1;
                freeBack();
            } else {
                enter.restart();
            }
        }
        shownOnce = true;
    }
    // the old picture, once the new one covers the screen
    function freeBack() {
        if (back.path !== source && back.path !== Wallpapers.currentStill) {
            back.path = "";
            back.source = "";
        }
    }

    // ---- the wave: 0 → 1 as the wavy edge crosses the screen ----
    property real wave: 1
    readonly property bool waving: wave < 1
    readonly property real waveAmp: 46
    readonly property real waveLength: 340
    // what's already in: everything left of a wavy edge that travels right, rippling as it goes
    readonly property var wavePoints: {
        const pts = [Qt.point(-10, -10)];
        const H = height, A = waveAmp, L = waveLength;
        const edge = wave * (width + 2 * A + 40) - A;
        for (let y = -10; y <= H + 10; y += 12)
            pts.push(Qt.point(edge + A * Math.sin(y / L * Math.PI * 2 + wave * 7), y));
        pts.push(Qt.point(-10, H + 10));
        return pts;
    }
    NumberAnimation {
        id: sweep
        target: win
        property: "wave"
        from: 0
        to: 1
        duration: 1300
        easing.type: Easing.InOutCubic
        onFinished: win.freeBack()
    }
    Item {
        id: waveMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Shape {
            anchors.fill: parent
            ShapePath {
                fillColor: "white"
                strokeWidth: -1
                PathPolyline { path: win.wavePoints }
            }
        }
    }

    function onImageReady(img) {
        if (img === back && img.path !== "" && img.path === (win.video ? Wallpapers.currentStill : win.source))
            reveal();
    }

    // a double-click on the desktop: the picker, with the keyboard (arrows, Esc) at once
    MouseArea {
        anchors.fill: parent
        z: 5 // above the video layer
        acceptedButtons: Qt.LeftButton
        onDoubleClicked: ShellState.openByCommand(win.modelData.name, "wallpaper")
    }

    // the still turns up a moment after a video is picked
    Connections {
        target: Wallpapers
        function onCurrentStillChanged() {
            if (win.video)
                win.load();
        }
    }

    Loader {
        anchors.fill: parent
        z: 3
        active: win.video && VideoWallpaper.checked && !VideoWallpaper.available // (mpvpaper plays it, outside the shell, when it can)
        source: "VideoLayer.qml"
        onLoaded: item.path = Qt.binding(() => win.source)
    }

    WallpaperImage {
        id: imgA
        onStatusChanged: if (status === Image.Ready) win.onImageReady(this)
    }

    WallpaperImage {
        id: imgB
        onStatusChanged: if (status === Image.Ready) win.onImageReady(this)
    }

    ParallelAnimation {
        id: enter

        NumberAnimation {
            target: win.front
            property: "opacity"
            from: 0
            to: 1
            duration: Motion.reduceMotion || !Settings.wallpaperFade ? 0 : 750
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: win.front
            property: "scale"
            from: 1.06
            to: 1
            duration: Motion.reduceMotion || !Settings.wallpaperFade ? 0 : 1100
            easing.type: Easing.OutCubic
        }

        // Free the old image once the new one covers the screen.
        onFinished: win.freeBack()
    }

    component WallpaperImage: Image {
        id: wimg
        property string path: ""
        // while the wave sweeps it in, only what's left of the edge shows (a soft edge)
        layer.enabled: win.waving && win.front === wimg
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: waveMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.25
        }
        anchors.fill: parent
        opacity: 0
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(win.width, win.height)
        asynchronous: true
        cache: false
        smooth: true
        mipmap: false
    }
}
