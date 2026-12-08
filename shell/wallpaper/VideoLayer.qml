import QtQuick
import QtMultimedia

// A video wallpaper: muted, looping, cropped to fill the screen, fading in once it
// plays. Its own file, loaded only for a video: QtMultimedia comes from the Nix
// package's QML path (nix/package.nix), so without it only this fails to load and
// the shell carries on with the still.
Item {
    id: layer

    property string path: ""
    property bool paused: false

    opacity: video.playbackState === MediaPlayer.PlayingState || video.playbackState === MediaPlayer.PausedState ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }

    Video {
        id: video
        anchors.fill: parent
        source: layer.path ? "file://" + layer.path.split("/").map(encodeURIComponent).join("/") : ""
        muted: true
        loops: MediaPlayer.Infinite
        fillMode: VideoOutput.PreserveAspectCrop
        autoPlay: true
        onErrorOccurred: (error, errorString) => console.warn("video wallpaper:", errorString)
    }

    onPausedChanged: paused ? video.pause() : video.play()
}
