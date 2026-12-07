import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

// The shell draws the wallpaper itself, with no external daemon.
// Changes crossfade with a slight scale settle.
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
    property Image front: imgA
    readonly property Image back: front === imgA ? imgB : imgA

    onSourceChanged: load()
    Component.onCompleted: load()

    function load() {
        if (front.path === source)
            return;
        back.path = source;
        back.source = Wallpapers.toUrl(source);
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
        if (img === back && img.path !== "" && img.path === source)
            reveal();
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
