import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Clock panel (opened from the dashboard's clock): the time with seconds, a
// countdown timer with presets and a stopwatch with laps. Both keep running
// with the panel closed (services/Timers.qml).
Item {
    id: root

    required property string output

    readonly property int cardW: 236

    implicitWidth: cardW * 2 + 12
    implicitHeight: col.implicitHeight

    SystemClock {
        id: clock
        enabled: root.visible // seconds only tick while the panel shows
        precision: SystemClock.Seconds
    }

    Column {
        id: col
        width: parent.width
        spacing: 14

        PanelHeader {
            width: parent.width
            back: true
            output: root.output
            code: 0xF0150 // clock-outline
            title: "Clock"
            subtitle: Timers.pomodoro && Timers.running ? (Timers.phase === "focus" ? "Focusing" : "On a break") : Timers.running ? "Counting down" : Timers.swRunning ? "On the clock" : "Keeping time"

            StyledText {
                text: Appearance.locale.toString(clock.date, Settings.timeFormatSeconds)
                font.family: Appearance.font.mono
                font.pixelSize: 30
                font.weight: Font.DemiBold
            }
        }

        Rule { width: parent.width }

        Row {
            spacing: 12

            // ================= timer =================
            Card {
                corner: "left"
                Column {
                    width: parent.width
                    spacing: 10

                    // "Timer", or the pomodoro's phase and where it is in the set; the pill
                    // beside it turns the pomodoro on and off
                    Item {
                        width: parent.width
                        height: pomoPill.height
                        Caps {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, parent.width - pomoPill.width - 8)
                            elide: Text.ElideRight
                            text: Timers.pomodoro ? Timers.phaseLabel + " · " + Timers.setPosition + "/" + Settings.pomoEvery : "Timer"
                            color: Timers.pomodoro ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
                        }
                        MouseArea {
                            id: pomoPill
                            anchors.right: parent.right
                            width: pomoText.implicitWidth + 16
                            height: 20
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Timers.pomodoro ? Timers.pomodoroStop() : Timers.pomodoroStart()
                            Rectangle {
                                anchors.fill: parent
                                radius: Appearance.round(height)
                                color: Timers.pomodoro ? Appearance.m3.primary : pomoPill.containsMouse ? Appearance.m3.surfaceContainerHighest : "transparent"
                                border.width: Timers.pomodoro ? 0 : 1
                                border.color: Appearance.color.border
                                Behavior on color { ColorAnimation { duration: Motion.fade } }
                            }
                            Caps {
                                id: pomoText
                                anchors.centerIn: parent
                                text: "Pomodoro"
                                font.pixelSize: 9
                                color: Timers.pomodoro ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg
                            }
                        }
                    }
                    // the time; double-click to type a new one. Digits enter from the
                    // right like a microwave and the colons place themselves as you type:
                    // 2 → 0:02, 201 → 2:01, 12500 → 1:25:00. Backspace drops the last digit.
                    Item {
                        id: timeBox
                        property bool editing: false
                        property bool invalid: false
                        property string digits: ""
                        property bool fresh: false // just opened: the first digit replaces it all
                        width: parent.width
                        height: 41

                        // "201" → "2:01"; "12500" → "1:25:00"
                        function shape(d) {
                            if (d === "")
                                return "0:00";
                            const p = d.padStart(3, "0");
                            const s = p.slice(-2);
                            const rest = p.slice(0, -2);
                            if (rest.length <= 2)
                                return String(Number(rest)) + ":" + s;
                            return String(Number(rest.slice(0, -2))) + ":" + rest.slice(-2) + ":" + s;
                        }
                        // the same digits as a duration; seconds/minutes past 59 roll over
                        function toMs(d) {
                            const p = d.padStart(6, "0");
                            return ((Number(p.slice(0, 2)) * 60 + Number(p.slice(2, 4))) * 60 + Number(p.slice(4))) * 1000;
                        }

                        function begin() {
                            digits = Timers.format(Timers.remaining, false).replace(/\D/g, "").replace(/^0+/, "");
                            fresh = true;
                            invalid = false;
                            editing = true;
                            keyTarget.forceActiveFocus();
                        }
                        function commit() {
                            const ms = toMs(digits);
                            if (ms <= 0) {
                                invalid = true;
                                return;
                            }
                            Timers.setMs(ms);
                            editing = false;
                        }

                        StyledText {
                            id: shown
                            anchors.verticalCenter: parent.verticalCenter
                            text: timeBox.editing ? timeBox.shape(timeBox.digits) : Timers.format(Timers.remaining, false)
                            font.family: Appearance.font.mono
                            font.pixelSize: 34
                            font.weight: Font.Medium
                            color: timeBox.invalid || (!timeBox.editing && Timers.remaining === 0) ? Appearance.m3.error : Appearance.m3.surfaceFg

                            // while fresh, the whole value is "selected"
                            Rectangle {
                                z: -1
                                anchors.fill: parent
                                anchors.margins: -2
                                radius: Appearance.corner(6)
                                visible: timeBox.editing && timeBox.fresh
                                color: Appearance.m3.secondaryContainer
                            }
                        }
                        // caret after the last digit
                        Rectangle {
                            id: caret
                            visible: timeBox.editing && !timeBox.fresh
                            x: shown.x + shown.implicitWidth + 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2
                            height: 30
                            color: Appearance.m3.surfaceFg
                            SequentialAnimation on opacity {
                                running: caret.visible
                                loops: Animation.Infinite
                                NumberAnimation { to: 0; duration: 530; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 1; duration: 530; easing.type: Easing.InOutQuad }
                            }
                        }
                        // no pointer change: it's a number you happen to be able to edit
                        MouseArea {
                            anchors.fill: parent
                            onDoubleClicked: timeBox.begin()
                        }

                        Item {
                            id: keyTarget
                            readonly property bool typing: timeBox.editing // holds the island open
                            onActiveFocusChanged: if (!activeFocus) timeBox.editing = false
                            Keys.onPressed: event => {
                                if (!timeBox.editing)
                                    return;
                                if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
                                    const d = String(event.key - Qt.Key_0);
                                    timeBox.digits = timeBox.fresh ? (d === "0" ? "" : d)
                                        : (timeBox.digits + d).replace(/^0+/, "").slice(0, 6);
                                    timeBox.fresh = false;
                                    timeBox.invalid = false;
                                } else if (event.key === Qt.Key_Backspace) {
                                    timeBox.digits = timeBox.fresh ? "" : timeBox.digits.slice(0, -1);
                                    timeBox.fresh = false;
                                    timeBox.invalid = false;
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    timeBox.commit();
                                } else {
                                    // Esc (and anything else) goes up to the island: it drops
                                    // the focus, which ends the edit, and returns to the dashboard
                                    return;
                                }
                                event.accepted = true;
                            }
                        }
                        Rectangle {
                            visible: timeBox.editing
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: timeBox.invalid ? Appearance.m3.error : Appearance.m3.outline
                        }
                    }
                    Item {
                        width: parent.width
                        height: 5
                        Meter {
                            visible: !timeBox.editing
                            width: parent.width
                            implicitHeight: 5
                            value: Timers.progress
                        }
                        Caps {
                            visible: timeBox.editing && timeBox.invalid
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Type a time above zero"
                            color: Appearance.m3.error
                            font.pixelSize: 9
                        }
                        // while editing, the way out: keycaps (they overhang the 5 px slot into
                        // the column's spacing, which leaves room)
                        Row {
                            visible: timeBox.editing && !timeBox.invalid
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5
                            Keycap { anchors.verticalCenter: parent.verticalCenter; text: "Enter"; size: 15 }
                            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "set"; font.pixelSize: 10; color: Appearance.m3.outline; rightPadding: 6 }
                            Keycap { anchors.verticalCenter: parent.verticalCenter; text: "Esc"; size: 15 }
                            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "cancel"; font.pixelSize: 10; color: Appearance.m3.outline }
                        }
                    }
                    // presets; in a pomodoro, its phases (picking one jumps to it)
                    Segmented {
                        visible: !Timers.pomodoro
                        segmentWidth: (parent.width - 18) / 4
                        model: [
                            { key: "1", label: "1m" },
                            { key: "5", label: "5m" },
                            { key: "10", label: "10m" },
                            { key: "25", label: "25m" }
                        ]
                        current: Timers.running ? "" : String(Timers.duration / 60000)
                        onPicked: key => Timers.setMinutes(Number(key))
                    }
                    Segmented {
                        visible: Timers.pomodoro
                        segmentWidth: (parent.width - 12) / 3
                        model: [
                            { key: "focus", label: "Focus" },
                            { key: "short", label: "Break" },
                            { key: "long", label: "Long" }
                        ]
                        current: Timers.phase
                        onPicked: key => Timers.startPhase(key)
                    }
                    Row {
                        spacing: 8
                        Btn {
                            main: true
                            code: Timers.running ? 0xF03E4 : 0xF040A // pause / play
                            onClicked: Timers.toggle()
                        }
                        // in a pomodoro: on to the next phase, and stop
                        Btn {
                            label: Timers.pomodoro ? "" : "+1m"
                            code: 0xF04AD // skip-next
                            onClicked: Timers.pomodoro ? Timers.pomodoroSkip() : Timers.addMinutes(1)
                        }
                        Btn {
                            code: Timers.pomodoro ? 0xF04DB : 0xF0450 // stop / restart
                            onClicked: Timers.pomodoro ? Timers.pomodoroStop() : Timers.reset()
                        }
                    }
                }
            }

            // ================= stopwatch =================
            Card {
                corner: "right"
                Column {
                    width: parent.width
                    spacing: 10

                    Caps { text: "Stopwatch" }
                    StyledText {
                        text: Timers.format(Timers.elapsed, true)
                        font.family: Appearance.font.mono
                        font.pixelSize: 34
                        font.weight: Font.Medium
                    }
                    // the last laps, newest first
                    Column {
                        width: parent.width
                        height: 3 * 17 + 4
                        spacing: 4
                        Repeater {
                            model: Timers.laps.slice(0, 3)
                            delegate: Row {
                                id: lapRow
                                required property var modelData
                                required property int index
                                // the racing details (Geist) read laps like a timing screen:
                                // each lap's own time, purple for the best of all, green when it
                                // beat the lap before, yellow when it was slower
                                readonly property real own: modelData - (Timers.laps[index + 1] ?? 0)
                                readonly property real before: index + 1 < Timers.laps.length ? Timers.laps[index + 1] - (Timers.laps[index + 2] ?? 0) : -1
                                readonly property real best: Math.min(...Timers.laps.map((t, i) => t - (Timers.laps[i + 1] ?? 0)))
                                readonly property color sector: Timers.laps.length > 1 && own <= best ? Appearance.timing.best
                                    : before >= 0 && own < before ? Appearance.timing.better
                                    : before >= 0 ? Appearance.timing.slower : Appearance.m3.outline
                                width: parent.width
                                Rectangle {
                                    visible: Appearance.racing
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 3
                                    height: 11
                                    radius: 1
                                    color: lapRow.sector
                                }
                                Item {
                                    visible: Appearance.racing
                                    width: 8
                                    height: 1
                                }
                                StyledText {
                                    width: parent.width - lapTime.width - (Appearance.racing ? 11 : 0)
                                    text: "Lap " + (Timers.laps.length - lapRow.index)
                                    font.family: Appearance.font.mono
                                    font.pixelSize: Appearance.font.small
                                    color: Appearance.m3.surfaceVariantFg
                                }
                                StyledText {
                                    id: lapTime
                                    text: Appearance.racing ? Timers.format(lapRow.own, true) : Timers.format(lapRow.modelData, true)
                                    font.family: Appearance.font.mono
                                    font.pixelSize: Appearance.font.small
                                    color: Appearance.racing ? lapRow.sector : Appearance.m3.surfaceFg
                                }
                            }
                        }
                        StyledText {
                            visible: Timers.laps.length === 0
                            text: "No laps yet"
                            color: Appearance.m3.outline
                            font.pixelSize: Appearance.font.small
                        }
                    }
                    Row {
                        spacing: 8
                        Btn {
                            main: true
                            code: Timers.swRunning ? 0xF03E4 : 0xF040A // pause / play
                            onClicked: Timers.swToggle()
                        }
                        Btn {
                            code: 0xF023B // flag: lap
                            onClicked: Timers.swLap()
                        }
                        Btn {
                            code: 0xF0450 // restart
                            onClicked: Timers.swReset()
                        }
                    }
                }
            }
        }
    }

    // tonal card
    component Card: Rectangle {
        default property alias content: inner.data
        property string corner: "" // "left" | "right": the island corner it sits in
        width: root.cardW
        height: 196
        radius: Appearance.corner(24)
        // concentric with the island's corner where it touches it
        bottomLeftRadius: corner === "left" ? Appearance.island.innerRadius : radius
        bottomRightRadius: corner === "right" ? Appearance.island.innerRadius : radius
        color: Appearance.m3.surfaceContainer
        // a fine border, as Geist draws its cards
        border.width: Appearance.geist ? 1 : 0
        border.color: Appearance.m3.outlineVariant
        Item {
            id: inner
            x: 16
            y: 14
            width: parent.width - 32
            height: parent.height - 28
        }
    }

    // round button: `main` is the filled one; a `label` replaces the glyph
    component Btn: MouseArea {
        id: btn
        property int code
        property string label
        property bool main: false

        width: label ? 52 : 40
        height: 40
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        Rectangle {
            anchors.fill: parent
            radius: btn.main && btn.pressed ? 12 : height / 2
            color: btn.main ? (btn.containsMouse ? Appearance.color.accentHover : Appearance.m3.primary)
                : Appearance.m3.surfaceContainerHighest
            Behavior on radius { Anim {} }
            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }
        Icon {
            anchors.centerIn: parent
            visible: !btn.label
            code: btn.code
            font.pixelSize: 16
            color: btn.main ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
        }
        StyledText {
            anchors.centerIn: parent
            visible: btn.label !== ""
            text: btn.label
            font.family: Appearance.font.mono
            font.pixelSize: Appearance.font.small
        }
    }
}
