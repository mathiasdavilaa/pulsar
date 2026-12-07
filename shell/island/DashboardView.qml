import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The island expanded (the control center), drawn with Zenith's shapes:
//  left   — a thick volume slider (› opens the sound panel), tonal tiles (network,
//           bluetooth, focus, batteries) and a media tile
//  middle — a date card with an analog "cookie" clock (opens the clock panel)
//  right  — the month calendar (opens the reminders)
// Tiles and cards with a `target` open that panel inside the notch.
Item {
    id: root

    required property string output

    readonly property int gap: 10
    readonly property int leftW: 380
    readonly property int tileH: 56

    implicitWidth: leftW + gap + 200 + gap + 252
    implicitHeight: leftCol.implicitHeight

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ================= left: slider, tiles, media =================
    Column {
        id: leftCol
        width: root.leftW
        spacing: 8

        // ---- volume: a thick pill slider with a split handle ----
        MouseArea {
            id: slider
            width: parent.width - 48 // room for the sound panel button
            height: 40
            enabled: Audio.ready
            cursorShape: Qt.PointingHandCursor
            readonly property real value: Audio.muted ? 0 : Audio.volume
            readonly property real fillW: height + (width - height - 10) * value

            function set(x) { Audio.setVolume((x - height / 2) / (width - height - 10)); }
            onPressed: mouse => set(mouse.x)
            onPositionChanged: mouse => { if (pressed) set(mouse.x); }
            onWheel: wheel => Audio.setVolume(Audio.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))

            // the rest of the track, after the handle
            Rectangle {
                x: slider.fillW + 10
                width: parent.width - x
                height: parent.height
                radius: 12
                color: Appearance.m3.surfaceContainerHigh
                visible: width > 2
            }
            // filled part
            Rectangle {
                width: slider.fillW
                height: parent.height
                radius: 20
                color: Appearance.m3.primary
                Behavior on width { Anim {} }
            }
            // handle: a thin bar in the gap
            Rectangle {
                x: slider.fillW + 3
                anchors.verticalCenter: parent.verticalCenter
                width: 4
                height: parent.height + 4
                radius: 2
                color: Appearance.m3.primary
                Behavior on x { Anim {} }
            }
            Icon {
                x: 13
                anchors.verticalCenter: parent.verticalCenter
                code: Audio.icon
                font.pixelSize: 16
                color: Appearance.m3.primaryFg
            }
            StyledText {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                visible: slider.value < 0.85
                text: Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%"
                color: Appearance.m3.surfaceVariantFg
                font.pixelSize: Appearance.font.small
                font.features: { "tnum": 1 }
            }

            // a round button beside the slider opens the sound panel
            OpenButton {
                x: parent.width + 8
                anchors.verticalCenter: parent.verticalCenter
                target: "sound"
            }
        }

        // ---- tiles ----
        Row {
            spacing: 8
            Tile {
                width: (root.leftW - 8) / 2
                code: Net.icon
                title: Net.kind === "wired" ? "Ethernet" : Net.kind === "wifi" ? "Wi-Fi" : "Offline"
                subtitle: Net.kind === "wifi" ? Net.label : Net.kind === "wired" ? "Connected" : ""
                on_: Net.kind !== "none"
                target: "network"
            }
            Tile {
                width: (root.leftW - 8) / 2
                code: Bt.stateIcon
                title: "Bluetooth"
                subtitle: !Bt.available ? "No adapter" : !Bt.enabled ? "Off" : Bt.connected.length > 0 ? Bt.connected[0].name : "On"
                on_: Bt.enabled
                target: "bluetooth"
                onActivated: Bt.setEnabled(!Bt.enabled)
            }
        }
        Row {
            id: row2
            spacing: 8
            readonly property bool hasBatteries: Battery.present || Battery.peripherals.length > 0
            readonly property real batteryW: hasBatteries ? battTile.implicitW : 0

            // (notifications live in the peek's bell; focus takes the room)
            readonly property real focusW: root.leftW - row2.batteryW - (row2.hasBatteries ? 8 : 0)
            Tile {
                width: row2.focusW
                code: 0xF05DD // bullseye
                title: "Focus"
                subtitle: ShellState.focus ? "No pop-ups, pills away" : "Off"
                on_: ShellState.focus
                onActivated: ShellState.focus = !ShellState.focus
            }
            // every battery: the laptop's and the connected devices'
            Rectangle {
                id: battTile
                readonly property real implicitW: badges.implicitWidth + 32
                visible: row2.hasBatteries
                width: implicitW
                height: root.tileH
                radius: 20
                color: battOpen.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                OpenArea { id: battOpen; target: "power" }
                BatteryBadges {
                    id: badges
                    anchors.centerIn: parent
                    iconSize: 14
                    textSize: Appearance.font.small
                }
            }
        }

        // ---- media tile ----
        Rectangle {
            width: parent.width
            height: 64
            radius: 22
            bottomLeftRadius: Appearance.island.innerRadius // sits in the island's corner
            color: mediaOpen.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh

            // the tile (outside its buttons) opens the media panel on the pill
            OpenArea { id: mediaOpen; target: "media" }

            StyledText {
                anchors.centerIn: parent
                visible: !Media.active
                text: "Nothing playing"
                color: Appearance.m3.outline
            }

            ClippingRectangle {
                id: art
                visible: Media.active
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 48
                height: 48
                radius: 14 // concentric with the tile: 22 − the 8 px gap
                color: Appearance.m3.surfaceContainerHighest
                Image {
                    anchors.fill: parent
                    source: Media.art
                    sourceSize: Qt.size(96, 96)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
            Column {
                visible: Media.active
                anchors.left: art.right
                anchors.leftMargin: 12
                anchors.right: controls.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    width: parent.width
                    text: Media.title
                    elide: Text.ElideRight
                    font.weight: Font.Medium
                }
                StyledText {
                    width: parent.width
                    visible: text !== ""
                    text: Media.artist
                    elide: Text.ElideRight
                    color: Appearance.m3.surfaceVariantFg
                    font.pixelSize: Appearance.font.small
                }
            }
            Row {
                id: controls
                visible: Media.active
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                IconButton { code: 0xF04AE; onClicked: Media.previous() }   // skip-previous
                IconButton {
                    code: Media.playing ? 0xF03E4 : 0xF040A                   // pause / play
                    filled: true
                    onClicked: Media.toggle()
                }
                IconButton { code: 0xF04AD; onClicked: Media.next() }       // skip-next
            }
        }
    }

    // ================= middle: date + cookie clock =================
    Rectangle {
        id: clockCard
        anchors.left: leftCol.right
        anchors.leftMargin: root.gap
        width: 200
        height: root.implicitHeight
        radius: 28
        color: Appearance.m3.surfaceContainer

        OpenArea { target: "clock" } // the clock card opens the clock panel

        // ISO week number
        readonly property int week: {
            const d = new Date(Date.UTC(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate()));
            const day = d.getUTCDay() || 7;
            d.setUTCDate(d.getUTCDate() + 4 - day);
            const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
            return Math.ceil(((d - yearStart) / 86400000 + 1) / 7);
        }

        Column {
            x: 18
            y: 16
            spacing: 0
            StyledText {
                text: Appearance.locale.toString(clock.date, "dddd")
                color: Appearance.m3.surfaceVariantFg
                font.pixelSize: Appearance.font.small
            }
            StyledText {
                text: Appearance.locale.toString(clock.date, "MMMM d")
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
        }
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 16
            width: weekText.implicitWidth + 14
            height: 20
            radius: 10
            color: Appearance.m3.primary
            StyledText {
                id: weekText
                anchors.centerIn: parent
                text: "W" + clockCard.week
                color: Appearance.m3.primaryFg
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }

        // analog clock on a cookie: a thick hour hand and a dot for the minutes
        Item {
            id: dial
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            width: Math.min(parent.width - 28, parent.height - 76)
            height: width

            readonly property real hourAngle: (clock.date.getHours() % 12 + clock.date.getMinutes() / 60) * 30
            readonly property real minuteAngle: clock.date.getMinutes() * 6

            Cookie {
                anchors.fill: parent
                waves: 9
                amplitude: 0.08
                color: Appearance.m3.primary
            }
            // hour hand
            Rectangle {
                x: dial.width / 2 - width / 2
                y: dial.height / 2 - height + width / 2
                width: 14
                height: dial.height * 0.3
                radius: width / 2
                color: Appearance.m3.primaryFg
                transform: Rotation {
                    origin.x: 7
                    origin.y: dial.height * 0.3 - 7
                    angle: dial.hourAngle
                }
            }
            // minute dot near the rim
            Rectangle {
                readonly property real r: dial.width / 2 - 18
                readonly property real a: (dial.minuteAngle - 90) * Math.PI / 180
                x: dial.width / 2 + r * Math.cos(a) - width / 2
                y: dial.height / 2 + r * Math.sin(a) - height / 2
                width: 12
                height: 12
                radius: 6
                color: Appearance.m3.surfaceContainerHighest
            }
            Rectangle {
                anchors.centerIn: parent
                width: 6
                height: 6
                radius: 3
                color: Appearance.m3.primary
            }
        }
    }

    // ================= right: month calendar =================
    // Its top-right corner is cut away for two round buttons, session and settings:
    // a capsule-shaped cut whose inner corner is concentric with the left button
    // (radius = button's + gap); the two corners it makes with the card's edges are
    // softly rounded.
    Item {
        id: cal
        anchors.left: clockCard.right
        anchors.leftMargin: root.gap
        width: 252
        height: root.implicitHeight

        readonly property real btn: 36    // the session and settings buttons
        readonly property real btnGap: 6  // between the two buttons
        readonly property real cutGap: 6  // between the buttons and the card
        readonly property real cut: btn + cutGap                // the cut's depth
        readonly property real cutW: btn * 2 + btnGap + cutGap  // and its width
        readonly property real soft: 9    // the cut's outer corners
        readonly property real rr: 28
        readonly property real rb: Appearance.island.innerRadius // sits in the island's corner

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: Appearance.m3.surfaceContainer
                readonly property real w: cal.width
                readonly property real h: cal.height
                readonly property real c: cal.cut
                readonly property real s: cal.soft
                readonly property real r: cal.btn / 2 + cal.cutGap
                startX: cal.rr
                startY: 0
                PathLine { x: cal.width - cal.cutW - cal.soft; y: 0 }
                PathArc { x: cal.width - cal.cutW; y: cal.soft; radiusX: cal.soft; radiusY: cal.soft }
                PathLine { x: cal.width - cal.cutW; y: cal.btn / 2 }
                PathArc {
                    x: cal.width - cal.btn - cal.btnGap - cal.btn / 2
                    y: cal.cut
                    radiusX: cal.btn / 2 + cal.cutGap
                    radiusY: cal.btn / 2 + cal.cutGap
                    direction: PathArc.Counterclockwise
                }
                PathLine { x: cal.width - cal.soft; y: cal.cut }
                PathArc { x: cal.width; y: cal.cut + cal.soft; radiusX: cal.soft; radiusY: cal.soft }
                PathLine { x: cal.width; y: cal.height - cal.rb }
                PathArc { x: cal.width - cal.rb; y: cal.height; radiusX: cal.rb; radiusY: cal.rb }
                PathLine { x: cal.rr; y: cal.height }
                PathArc { x: 0; y: cal.height - cal.rr; radiusX: cal.rr; radiusY: cal.rr }
                PathLine { x: 0; y: cal.rr }
                PathArc { x: cal.rr; y: 0; radiusX: cal.rr; radiusY: cal.rr }
            }
        }

        property int offset: 0 // months away from the current one
        readonly property date month: new Date(clock.date.getFullYear(), clock.date.getMonth() + offset, 1)
        readonly property date first: {
            const lead = (month.getDay() - Appearance.firstDay + 7) % 7;
            return new Date(month.getFullYear(), month.getMonth(), 1 - lead);
        }
        readonly property real cellW: (width - 24) / 7
        readonly property real cellH: (height - 64) / 6

        // back to this month whenever the island closes and reopens
        onVisibleChanged: offset = 0

        // a click on the card opens the reminders (on today; a day cell picks its day)
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Reminders.selected = clock.date;
                ShellState.open(root.output, "reminders");
            }
        }
        StyledText {
            x: 18
            y: 16
            // the month alone this year, short with the year otherwise: the cut leaves room
            // for no more
            text: Appearance.locale.toString(cal.month, cal.month.getFullYear() === clock.date.getFullYear() ? "MMMM" : "MMM yyyy")
            font.weight: Font.DemiBold
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: cal.cutW + 2 // left of the cut
            y: 11
            IconButton { code: 0xF0141; size: 28; onClicked: cal.offset-- } // chevron-left
            IconButton { code: 0xF0142; size: 28; onClicked: cal.offset++ } // chevron-right
        }
        // the session button (screensaver, lock, power), in the cut left of settings
        MouseArea {
            id: power
            x: cal.width - cal.btn * 2 - cal.btnGap
            y: 0
            width: cal.btn
            height: cal.btn
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.open(root.output, "session")
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: power.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                Behavior on color { ColorAnimation { duration: Motion.hover } }
            }
            Icon {
                anchors.centerIn: parent
                code: 0xF0425 // power
                font.pixelSize: 17
            }
        }
        // the settings button, in the cut
        MouseArea {
            id: gear
            x: cal.width - width
            y: 0
            width: cal.btn
            height: cal.btn
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.open(root.output, "settings")
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: gear.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                Behavior on color { ColorAnimation { duration: Motion.hover } }
            }
            Icon {
                anchors.centerIn: parent
                code: 0xF0493 // cog
                font.pixelSize: 17
                rotation: gear.containsMouse ? 60 : 0
                Behavior on rotation { Anim {} }
            }
        }

        // weekday initials
        Row {
            x: 12
            y: 42
            Repeater {
                model: 7
                delegate: StyledText {
                    required property int index
                    width: cal.cellW
                    horizontalAlignment: Text.AlignHCenter
                    text: Appearance.locale.dayName((Appearance.firstDay + index) % 7, Locale.ShortFormat).slice(0, 2)
                    color: Appearance.m3.outline
                    font.pixelSize: 10
                    font.weight: Font.Medium
                }
            }
        }

        Grid {
            x: 12
            y: 58
            columns: 7
            Repeater {
                model: 42
                delegate: MouseArea {
                    id: cell
                    required property int index
                    readonly property date date: new Date(cal.first.getFullYear(), cal.first.getMonth(), cal.first.getDate() + index)
                    readonly property bool inMonth: date.getMonth() === cal.month.getMonth()
                    readonly property bool isToday: date.toDateString() === clock.date.toDateString()
                    readonly property bool pending: { Reminders.items; return Reminders.pendingOn(date); }

                    width: cal.cellW
                    height: cal.cellH
                    cursorShape: Qt.PointingHandCursor
                    // open the reminders on this day
                    onClicked: {
                        Reminders.selected = date;
                        ShellState.open(root.output, "reminders");
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height) - 2
                        height: width
                        radius: width / 2
                        visible: cell.isToday
                        color: Appearance.m3.primary
                    }
                    StyledText {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: cell.pending ? -2 : 0
                        text: cell.date.getDate()
                        font.pixelSize: 11
                        font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                        font.features: { "tnum": 1 }
                        color: cell.isToday ? Appearance.m3.primaryFg
                            : cell.inMonth ? Appearance.m3.surfaceFg
                            : Appearance.m3.outline
                    }
                    // a reminder pending that day
                    Rectangle {
                        visible: cell.pending
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 6
                        width: 3
                        height: 3
                        radius: 1.5
                        color: cell.isToday ? Appearance.m3.primaryFg : Appearance.m3.primary
                    }
                }
            }
        }
    }

    // ---- building blocks ----

    // tonal tile: filled with the accent when on; an icon-only tile when untitled
    component Tile: MouseArea {
        id: tile
        property int code
        property string title
        property string subtitle
        property bool on_: false
        property string target: "" // a click opens this panel instead of `activated`
        signal activated

        onClicked: target ? ShellState.open(root.output, target) : activated()

        height: root.tileH
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        Rectangle {
            anchors.fill: parent
            radius: 20
            color: tile.on_ ? Appearance.m3.primary
                : tile.containsMouse ? Appearance.m3.surfaceContainerHighest
                : Appearance.m3.surfaceContainerHigh
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
        Rectangle {
            id: bubble
            x: tile.title ? 10 : (tile.width - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 36
            height: 36
            radius: 18
            color: tile.on_ ? Qt.alpha(Appearance.m3.primaryFg, 0.1) : "transparent"
            Icon {
                anchors.centerIn: parent
                code: tile.code
                font.pixelSize: 16
                color: tile.on_ ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
            }
        }
        Column {
            visible: tile.title !== ""
            anchors.left: bubble.right
            anchors.leftMargin: 8
            anchors.right: parent.right
            anchors.rightMargin: tile.target ? 30 : 12
            anchors.verticalCenter: parent.verticalCenter
            StyledText {
                width: parent.width
                text: tile.title
                elide: Text.ElideRight
                font.weight: Font.Medium
                color: tile.on_ ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
            }
            StyledText {
                width: parent.width
                visible: text !== ""
                text: tile.subtitle
                elide: Text.ElideRight
                font.pixelSize: 11
                color: tile.on_ ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg
                opacity: tile.on_ ? 0.7 : 1
            }
        }
        // a chevron marks tiles that open a panel
        Icon {
            visible: tile.target !== "" && tile.title !== ""
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            code: 0xF0142 // chevron-right
            font.pixelSize: 13
            color: tile.on_ ? Appearance.m3.primaryFg : Appearance.m3.outline
            opacity: 0.7
        }
    }

    component IconButton: MouseArea {
        id: ib
        property int code
        property bool filled: false
        property int size: 36

        width: size
        height: size
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        Rectangle {
            anchors.fill: parent
            radius: ib.filled ? (ib.pressed ? 10 : 14) : width / 2
            color: ib.filled ? Appearance.m3.primary
                : ib.containsMouse ? Appearance.m3.surfaceContainerHighest : "transparent"
            Behavior on radius { Anim {} }
            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }
        Icon {
            anchors.centerIn: parent
            code: ib.code
            font.pixelSize: ib.filled ? 17 : 15
            color: ib.filled ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
        }
    }

    // an invisible click area that opens a panel
    component OpenArea: MouseArea {
        property string target
        property bool fill: true
        anchors.fill: fill ? parent : undefined
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.open(root.output, target)
    }

    // round tonal button with a chevron that opens a panel
    component OpenButton: MouseArea {
        id: ob
        property string target
        width: 40
        height: 40
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ShellState.open(root.output, target)
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: ob.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }
        Icon {
            anchors.centerIn: parent
            code: 0xF0142 // chevron-right
            font.pixelSize: 15
        }
    }
}
