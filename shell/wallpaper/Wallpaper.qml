import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

// The shell draws the wallpaper itself, with no external daemon.
// Changes crossfade with a slight scale settle. A double-click on the bare desktop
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

    function reveal() {
        const incoming = back;
        incoming.z = 1;
        front.z = 0;
        front = incoming;
        enter.restart();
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
        active: win.video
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
        onFinished: {
            if (win.back.path !== win.source) {
                win.back.path = "";
                win.back.source = "";
            }
        }
    }

    component WallpaperImage: Image {
        property string path: ""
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
