import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Wallpaper picker, shown when the island expands into the "wallpaper" view (Zenith-style grid): a scrolling grid of square thumbnails
// (the applied one framed and tagged CURRENT) over a bottom bar with the folder.
// Click or Enter applies; arrows move the selection; Esc or the × closes.
Item {
    id: win

    property string output // the monitor it's on (Esc steps back through ShellState.stack there)

    readonly property int gap: 10
    readonly property int cell: 108
    readonly property int columns: 7
    readonly property int rows: 3

    implicitWidth: gap * 2 + cell * columns + 14
    implicitHeight: gap + cell * rows + 8 + gap + 52 + gap
    readonly property alias keyTarget: grid

    // Called when the panel opens.
    function reset() {
        pathField.text = Wallpapers.directory;
        Wallpapers.error = "";
        grid.currentIndex = Math.max(0, Wallpapers.indexOf(Wallpapers.current));
        grid.positionViewAtIndex(grid.currentIndex, GridView.Center);
    }

    // ---- the grid ----
    Rectangle {
        id: gridCard
        x: win.gap
        y: win.gap
        width: parent.width - win.gap * 2
        height: win.cell * win.rows + 8
        radius: Appearance.corner(22)
        color: Appearance.m3.surfaceContainerLow
        clip: true

        GridView {
            id: grid
            x: 4
            y: 4
            width: win.cell * win.columns
            height: parent.height - 8
            cellWidth: win.cell
            cellHeight: win.cell
            model: Wallpapers.model
            clip: true
            cacheBuffer: win.cell * 3
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: true
            highlightFollowsCurrentItem: false

            Keys.onReturnPressed: grid.applyCurrent()
            Keys.onEnterPressed: grid.applyCurrent()
            Keys.onEscapePressed: ShellState.stepBack(win.output)

            function applyCurrent() {
                if (currentItem)
                    Wallpapers.set(currentItem.path);
            }

            delegate: Item {
                id: tile
                required property int index
                required property string filePath
                required property string fileName
                readonly property string path: filePath
                readonly property bool applied: filePath === Wallpapers.current
                readonly property bool selected: GridView.isCurrentItem && grid.activeFocus

                width: win.cell
                height: win.cell

                Item {
                    anchors.fill: parent
                    anchors.margins: 4
                    scale: hover.pressed ? 0.94 : 1
                    Behavior on scale { Anim {} }

                    // frame: primary for the applied wallpaper, outline for keyboard selection
                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.corner(16)
                        color: tile.applied ? Appearance.m3.primary : "transparent"
                        border.width: tile.selected && !tile.applied ? 2 : 0
                        border.color: Appearance.m3.outline
                        Behavior on color { ColorAnimation { duration: Motion.fade } }
                    }

                    ClippingRectangle {
                        anchors.fill: parent
                        anchors.margins: tile.applied ? 4 : 0
                        anchors.bottomMargin: tile.applied ? 20 : 0
                        radius: tile.applied ? 12 : 16
                        color: Appearance.m3.surfaceContainerHighest
                        Behavior on anchors.bottomMargin { Anim {} }

                        Image {
                            anchors.fill: parent
                            // a video shows its still (made on demand)
                            source: { Wallpapers.stills; return Wallpapers.toUrl(Wallpapers.stillOf(tile.filePath)); }
                            sourceSize: Qt.size(win.cell * 1.2, win.cell * 1.2)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Motion.fade } }
                        }

                        // a video: a small play mark in the corner
                        Rectangle {
                            visible: Wallpapers.isVideo(tile.filePath)
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 6
                            width: 22
                            height: 22
                            radius: Appearance.corner(11)
                            color: Qt.alpha(Appearance.m3.surfaceContainerLowest, 0.75)
                            Icon {
                                anchors.centerIn: parent
                                code: 0xF040A // play
                                font.pixelSize: 11
                            }
                        }

                        // hover state layer
                        Rectangle {
                            anchors.fill: parent
                            color: Appearance.m3.surfaceFg
                            opacity: hover.containsMouse && !tile.applied ? 0.12 : 0
                            Behavior on opacity { NumberAnimation { duration: Motion.hover } }
                        }
                    }

                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 3
                        visible: tile.applied
                        text: "CURRENT"
                        color: Appearance.m3.primaryFg
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                    }

                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            grid.currentIndex = tile.index;
                            Wallpapers.set(tile.filePath);
                            grid.forceActiveFocus();
                        }
                    }
                }
            }

            StyledText {
                anchors.centerIn: parent
                visible: grid.count === 0
                text: "No images in this folder"
                color: Appearance.m3.surfaceVariantFg
            }
        }

        // slim scroll indicator, primary like Zenith's
        Rectangle {
            x: parent.width - 8
            width: 4
            radius: 2
            visible: grid.contentHeight > grid.height
            y: 8 + (parent.height - 16 - height) * (grid.contentY / Math.max(1, grid.contentHeight - grid.height))
            height: Math.max(30, (parent.height - 16) * grid.height / Math.max(1, grid.contentHeight))
            color: Appearance.m3.primary
            opacity: 0.8
        }
    }

    // ---- bottom bar: folder, count, close ----
    Item {
        x: win.gap
        y: gridCard.y + gridCard.height + win.gap
        width: parent.width - win.gap * 2
        height: 52

        Rectangle {
            id: pathBox
            anchors.left: parent.left
            anchors.right: count.left
            anchors.rightMargin: 10
            height: parent.height
            radius: Appearance.round(height)
            color: Appearance.m3.surfaceContainerHigh
            border.width: pathField.activeFocus ? 2 : 0
            border.color: Appearance.m3.primary

            Icon {
                id: folderIcon
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF024B
                color: Appearance.m3.primary
                font.pixelSize: 17
            }

            Rectangle {
                id: sep
                anchors.left: folderIcon.right
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: 22
                radius: 1
                color: Appearance.m3.outlineVariant
            }

            TextInput {
                id: pathField
                anchors.left: sep.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                color: Appearance.m3.surfaceFg
                selectionColor: Appearance.m3.secondaryContainer
                selectedTextColor: Appearance.m3.secondaryContainerFg
                font.family: Appearance.font.family
                font.pixelSize: Appearance.font.size
                selectByMouse: true
                clip: true
                onAccepted: {
                    Wallpapers.setDirectory(text);
                    grid.forceActiveFocus();
                }
                Keys.onEscapePressed: {
                    text = Wallpapers.directory;
                    Wallpapers.error = "";
                    grid.forceActiveFocus();
                }
            }

            // folder errors replace the hint on the right
            StyledText {
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                visible: Wallpapers.error !== ""
                text: Wallpapers.error
                color: Appearance.m3.error
                font.pixelSize: Appearance.font.small
            }
        }

        Rectangle {
            id: count
            anchors.right: close.left
            anchors.rightMargin: 10
            width: countText.implicitWidth + 32
            height: parent.height
            radius: Appearance.round(height)
            color: Appearance.m3.surfaceContainerHigh

            StyledText {
                id: countText
                anchors.centerIn: parent
                text: Wallpapers.count + (Wallpapers.count === 1 ? " image" : " images")
                color: Appearance.m3.surfaceVariantFg
                font.weight: Font.Medium
            }
        }

        MouseArea {
            id: close
            anchors.right: parent.right
            width: parent.height
            height: parent.height
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.collapse()

            Rectangle {
                anchors.fill: parent
                radius: Appearance.round(width)
                color: close.containsMouse ? Qt.lighter(Appearance.m3.error, 1.08) : Appearance.m3.error
                Behavior on color { ColorAnimation { duration: Motion.hover } }
            }
            Icon {
                anchors.centerIn: parent
                code: 0xF0156 // close
                color: Appearance.m3.errorFg
                font.pixelSize: 18
            }
        }
    }
}
