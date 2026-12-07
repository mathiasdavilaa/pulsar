import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Reminders panel (opened from the dashboard's calendar): the month on the left,
// with a dot under every day that has something pending, and the selected day's
// reminders on the right: tick them off, delete them, add new ones (an optional
// time makes it notify). Data lives in services/Reminders.qml.
Item {
    id: root

    required property string output

    readonly property int calW: 252
    readonly property int listW: 330
    readonly property int bodyH: 262

    implicitWidth: calW + 16 + listW
    implicitHeight: header.height + 14 + 1 + 14 + bodyH

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property var dayItems: { Reminders.items; return Reminders.on(Reminders.selected); }
    readonly property int pendingToday: { Reminders.items; return Reminders.on(clock.date).filter(r => !r.done).length; }

    PanelHeader {
        id: header
        width: parent.width
        back: true
        output: root.output
        code: 0xF009A // bell
        title: "Reminders"
        subtitle: root.pendingToday === 0 ? "Nothing pending today" : root.pendingToday + (root.pendingToday > 1 ? " things today" : " thing today")

        // the time with seconds, like the clock panel's
        StyledText {
            text: Appearance.locale.toString(secClock.date, Settings.timeFormatSeconds)
            font.family: Appearance.font.mono
            font.pixelSize: 30
            font.weight: Font.DemiBold
        }
    }
    SystemClock {
        id: secClock
        enabled: root.visible // only ticks while the panel shows
        precision: SystemClock.Seconds
    }

    Rule {
        id: rule
        y: header.height + 14
        width: parent.width
    }

    // ================= month =================
    Rectangle {
        id: cal
        y: rule.y + 15
        width: root.calW
        height: root.bodyH
        radius: 24
        bottomLeftRadius: Appearance.island.innerRadius // sits in the island's corner
        color: Appearance.m3.surfaceContainer

        property int offset: 0
        readonly property date month: new Date(clock.date.getFullYear(), clock.date.getMonth() + offset, 1)
        readonly property date first: {
            const lead = (month.getDay() - Appearance.firstDay + 7) % 7;
            return new Date(month.getFullYear(), month.getMonth(), 1 - lead);
        }
        readonly property real cellW: (width - 20) / 7
        readonly property real cellH: (height - 66) / 6

        // follow the selected day's month when the panel opens
        onVisibleChanged: if (visible) offset = (Reminders.selected.getFullYear() - clock.date.getFullYear()) * 12 + Reminders.selected.getMonth() - clock.date.getMonth()

        StyledText {
            x: 16
            y: 14
            text: Appearance.locale.toString(cal.month, "MMMM yyyy")
            font.weight: Font.DemiBold
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 8
            y: 9
            Nav { code: 0xF0141; onClicked: cal.offset-- }
            Nav { code: 0xF0142; onClicked: cal.offset++ }
        }
        Row {
            x: 10
            y: 40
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
            x: 10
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
                    readonly property bool isSelected: date.toDateString() === Reminders.selected.toDateString()
                    readonly property bool pending: { Reminders.items; return Reminders.pendingOn(date); }

                    width: cal.cellW
                    height: cal.cellH
                    hoverEnabled: true
                    onClicked: Reminders.selected = date

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height) - 2
                        height: width
                        radius: width / 2
                        color: cell.isSelected ? Appearance.m3.primary
                            : cell.containsMouse ? Appearance.m3.surfaceContainerHighest : "transparent"
                        border.width: cell.isToday && !cell.isSelected ? 1 : 0
                        border.color: Appearance.m3.outline
                    }
                    StyledText {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: cell.pending ? -2 : 0
                        text: cell.date.getDate()
                        font.pixelSize: 11
                        font.weight: cell.isSelected || cell.isToday ? Font.DemiBold : Font.Normal
                        font.features: { "tnum": 1 }
                        color: cell.isSelected ? Appearance.m3.primaryFg
                            : cell.inMonth ? Appearance.m3.surfaceFg : Appearance.m3.outline
                    }
                    // something pending that day
                    Rectangle {
                        visible: cell.pending
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 7
                        width: 4
                        height: 4
                        radius: 2
                        color: cell.isSelected ? Appearance.m3.primaryFg : Appearance.m3.primary
                    }
                }
            }
        }
    }

    // ================= the selected day =================
    Item {
        x: root.calW + 16
        y: cal.y
        width: root.listW
        height: root.bodyH

        Column {
            id: dayHead
            width: parent.width
            spacing: 2
            Caps {
                text: Reminders.selected.toDateString() === clock.date.toDateString() ? "Today"
                    : Appearance.locale.toString(Reminders.selected, "dddd")
            }
            StyledText {
                text: Appearance.locale.toString(Reminders.selected, "MMMM d")
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
        }

        Flickable {
            id: list
            y: dayHead.height + 10
            width: parent.width
            height: parent.height - y - addRow.height - 10
            contentHeight: listCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: listCol
                width: list.width
                spacing: 4

                Repeater {
                    model: root.dayItems
                    delegate: MouseArea {
                        id: row
                        required property var modelData
                        width: listCol.width
                        height: 36
                        hoverEnabled: true

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: row.containsMouse ? Appearance.m3.surfaceContainer : "transparent"
                        }
                        // check
                        MouseArea {
                            id: check
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 20
                            height: 20
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Reminders.toggle(row.modelData.id)
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: row.modelData.done ? Appearance.m3.primary : "transparent"
                                border.width: row.modelData.done ? 0 : 1.5
                                border.color: Appearance.m3.outline
                            }
                            Icon {
                                anchors.centerIn: parent
                                visible: row.modelData.done
                                code: 0xF012C
                                font.pixelSize: 12
                                color: Appearance.m3.primaryFg
                            }
                        }
                        StyledText {
                            anchors.left: check.right
                            anchors.leftMargin: 10
                            anchors.right: timeChip.visible ? timeChip.left : del.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.text
                            elide: Text.ElideRight
                            font.strikeout: row.modelData.done
                            color: row.modelData.done ? Appearance.m3.outline : Appearance.m3.surfaceFg
                        }
                        StyledText {
                            id: timeChip
                            visible: row.modelData.time !== ""
                            anchors.right: del.left
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.time
                            font.family: Appearance.font.mono
                            font.pixelSize: Appearance.font.small
                            color: row.modelData.done ? Appearance.m3.outline : Appearance.m3.surfaceVariantFg
                        }
                        MouseArea {
                            id: del
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 28
                            height: 28
                            opacity: row.containsMouse ? 1 : 0
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Reminders.remove(row.modelData.id)
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: del.containsMouse ? Appearance.m3.surfaceContainerHighest : "transparent"
                            }
                            Icon {
                                anchors.centerIn: parent
                                code: 0xF0156 // close
                                font.pixelSize: 13
                                color: Appearance.m3.surfaceVariantFg
                            }
                        }
                    }
                }
                StyledText {
                    visible: root.dayItems.length === 0
                    topPadding: 6
                    leftPadding: 4
                    text: "Nothing for this day"
                    color: Appearance.m3.outline
                    font.pixelSize: Appearance.font.small
                }
            }
        }

        // ---- add: text, optional time, Enter ----
        Rectangle {
            id: addRow
            anchors.bottom: parent.bottom
            width: parent.width
            height: 40
            radius: height / 2
            bottomRightRadius: Appearance.island.innerRadius // sits in the island's corner
            color: Appearance.m3.surfaceContainerHigh
            border.width: entry.activeFocus || timeEntry.activeFocus ? 1 : 0
            border.color: entry.activeFocus || timeEntry.activeFocus ? Appearance.m3.outline : Appearance.m3.outlineVariant

            property bool badTime: false

            function submit() {
                const t = Reminders.normTime(timeEntry.text);
                if (t === null) {
                    badTime = true;
                    timeEntry.forceActiveFocus();
                    return;
                }
                if (entry.text.trim() === "")
                    return;
                Reminders.add(Reminders.selected, entry.text, t);
                entry.text = "";
                timeEntry.text = "";
                badTime = false;
                entry.forceActiveFocus();
            }

            Icon {
                id: plus
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF0415 // plus
                font.pixelSize: 14
                color: Appearance.m3.outline
            }
            TextInput {
                id: entry
                anchors.left: plus.right
                anchors.leftMargin: 10
                anchors.right: enterKey.visible ? enterKey.left : timeBox.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                font.family: Appearance.font.family
                font.pixelSize: Appearance.font.size
                color: Appearance.m3.surfaceFg
                selectionColor: Appearance.m3.secondaryContainer
                selectedTextColor: Appearance.m3.surfaceFg
                selectByMouse: true
                onAccepted: addRow.submit()
                Keys.onTabPressed: event => { timeEntry.forceActiveFocus(); event.accepted = true; }
                StyledText {
                    visible: entry.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Add a reminder…"
                    color: Appearance.m3.outline
                }
            }
            // Enter adds it: a keycap that shows only once something is typed
            Keycap {
                id: enterKey
                visible: entry.text.trim() !== ""
                anchors.right: timeBox.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: "Enter"
                size: 16
            }
            // optional time, "930" or "9:30"
            Rectangle {
                id: timeBox
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 62
                height: 28
                radius: height / 2
                color: Appearance.m3.surfaceContainerHighest
                border.width: addRow.badTime ? 1 : 0
                border.color: addRow.badTime ? Appearance.m3.error : Appearance.m3.outlineVariant
                TextInput {
                    id: timeEntry
                    anchors.fill: parent
                    horizontalAlignment: TextInput.AlignHCenter
                    verticalAlignment: TextInput.AlignVCenter
                    maximumLength: 5
                    font.family: Appearance.font.mono
                    font.pixelSize: Appearance.font.small
                    color: addRow.badTime ? Appearance.m3.error : Appearance.m3.surfaceFg
                    // shaped into HH:mm while typing: digits only, the colon placed after the
                    // hour, a leading 0 when the first digit can't start an hour (9 → 09),
                    // and digits that would make an impossible time are refused
                    onTextEdited: {
                        addRow.badTime = false;
                        let d = text.replace(/\D/g, "").slice(0, 4);
                        if (d.length >= 1 && d[0] > "2")
                            d = ("0" + d).slice(0, 4);
                        if (d.length >= 2 && Number(d.slice(0, 2)) > 23)
                            d = d.slice(0, 1);
                        if (d.length >= 3 && d[2] > "5")
                            d = d.slice(0, 2);
                        const shaped = d.length > 2 ? d.slice(0, 2) + ":" + d.slice(2) : d;
                        if (shaped !== text) {
                            text = shaped;
                            cursorPosition = text.length;
                        }
                    }
                    onAccepted: addRow.submit()
                    Keys.onBacktabPressed: event => { entry.forceActiveFocus(); event.accepted = true; }
                }
                StyledText {
                    anchors.centerIn: parent
                    visible: timeEntry.text === ""
                    text: "HH:mm"
                    font.family: Appearance.font.mono
                    font.pixelSize: Appearance.font.small
                    color: Appearance.m3.outline
                }
            }
        }
    }

    component Nav: MouseArea {
        id: nav
        property int code
        width: 28
        height: 28
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: nav.containsMouse ? Appearance.m3.surfaceContainerHighest : "transparent"
        }
        Icon {
            anchors.centerIn: parent
            code: nav.code
            font.pixelSize: 14
            color: Appearance.m3.surfaceVariantFg
        }
    }
}
