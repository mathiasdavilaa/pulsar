import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// A quick prompt for one reminder (`pulsar call remind-prompt`): what, for today or
// tomorrow, and an optional time (which makes it notify). Enter adds it and closes;
// Esc closes without adding. The same row as the reminders panel's.
Item {
    id: root

    required property string output

    property string day: "today" // "today" | "tomorrow"
    property bool badTime: false

    implicitWidth: 460
    implicitHeight: header.height + 14 + row.height

    // fresh every time it opens, typing at once
    function reset() {
        entry.text = "";
        timeEntry.text = "";
        day = "today";
        badTime = false;
        entry.forceActiveFocus();
    }

    function submit() {
        const t = Reminders.normTime(timeEntry.text);
        if (t === null) {
            badTime = true;
            timeEntry.forceActiveFocus();
            return;
        }
        if (entry.text.trim() === "")
            return;
        const d = new Date();
        if (day === "tomorrow")
            d.setDate(d.getDate() + 1);
        Reminders.add(d, entry.text, t);
        ShellState.collapse();
    }

    PanelHeader {
        id: header
        width: parent.width
        code: 0xF009A // bell
        title: "New reminder"
        subtitle: timeEntry.text.length === 5 ? "Notifies at " + timeEntry.text : "Add a time to be notified"

        Segmented {
            current: root.day
            model: [{ key: "today", label: "Today" }, { key: "tomorrow", label: "Tomorrow" }]
            onPicked: k => {
                root.day = k;
                entry.forceActiveFocus();
            }
        }
    }

    // text, optional time, Enter
    Rectangle {
        id: row
        anchors.bottom: parent.bottom
        width: parent.width
        height: 40
        radius: Appearance.round(height)
        // it sits across the island's bottom: concentric with both corners
        bottomLeftRadius: Appearance.island.innerRadius
        bottomRightRadius: Appearance.island.innerRadius
        color: Appearance.m3.surfaceContainerHigh
        border.width: entry.activeFocus || timeEntry.activeFocus ? 1 : 0
        border.color: Appearance.m3.outline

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
            onAccepted: root.submit()
            Keys.onTabPressed: event => { timeEntry.forceActiveFocus(); event.accepted = true; }
            Keys.onEscapePressed: ShellState.stepBack(root.output) // one Esc, typing or not
            StyledText {
                visible: entry.text === ""
                anchors.verticalCenter: parent.verticalCenter
                text: "Remind me to…"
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
            radius: Appearance.round(height)
            color: Appearance.m3.surfaceContainerHighest
            border.width: root.badTime ? 1 : 0
            border.color: Appearance.m3.error
            TextInput {
                id: timeEntry
                anchors.fill: parent
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                maximumLength: 5
                font.family: Appearance.font.mono
                font.pixelSize: Appearance.font.small
                color: root.badTime ? Appearance.m3.error : Appearance.m3.surfaceFg
                onTextEdited: {
                    root.badTime = false;
                    const shaped = Reminders.shapeTime(text);
                    if (shaped !== text) {
                        text = shaped;
                        cursorPosition = text.length;
                    }
                }
                onAccepted: root.submit()
                Keys.onBacktabPressed: event => { entry.forceActiveFocus(); event.accepted = true; }
                Keys.onEscapePressed: ShellState.stepBack(root.output)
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
