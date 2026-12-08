import QtQuick
import qs.config
import qs.components
import qs.services

// The agent satellite (a SatellitePill), the agent's mark on the badge cookie:
//  working   — the mark turns, and it says what the agent does ("Editing
//              Island.qml", from the PreToolUse hook), else "Working"; the turn's
//              clock at the far end ("2:14"), "×2" before it when two agents work;
//              with a task list, a ring around the badge fills as steps get done
//  needs you — a permission request waits: the mark pulses, the border lights in
//              the agent's colour, "Needs you · Bash"; a click opens the request
//  finished  — the turn ended: the cookie lights with a ✓ (⚠ on an error) and the
//              project with the first line of the agent's last message, for a few
//              seconds (held while hovered; 2 s when you were already looking at
//              its terminal); a click takes you back to that terminal
// A new text fades in over the old (the activity changes every moment).
SatellitePill {
    id: root

    readonly property bool needsYou: Agents.pending.length > 0
    // (shown for its moment even while another session works: then back to that one)
    readonly property bool done: !needsYou && Agents.finished !== null
    readonly property bool busy: !needsYou && !done && Agents.working
    // working: what it's doing ("Editing Island.qml"), else "Working"; finished away
    // from its terminal: the project's name first ("shell · All done")
    readonly property string label: needsYou ? "Needs you" + (Agents.pending[0]?.tool ? " · " + Agents.pending[0].tool.replace(/^mcp__([^_]+(?:_[^_]+)*)__.*/, "$1") : "")
        : done ? (Agents.finished.project && !Agents.finished.quiet ? Agents.finished.project + " · " : "") + Agents.finished.text
        : Agents.activity || "Working"
    readonly property real maxText: done ? 240 : 180 // (what it does changes every moment: kept narrower)

    // the task list's progress (0..1), -1 without one
    readonly property var items: Agents.tasks?.items ?? []
    readonly property real progress: items.length ? items.filter(t => t.status === "completed").length / items.length : -1

    // at the far end while it works: how many agents (when more than one) and the turn's clock
    readonly property string meta: busy ? (Agents.active.length > 1 ? "×" + Agents.active.length + "  " : "") + Agents.elapsed(Agents.workingSince) : ""

    signal activated // Island decides: the request card, the terminal, or the agent view
    onClicked: activated()
    // hovering keeps the finished message up
    onContainsMouseChanged: Agents.holdFinished = containsMouse

    lit: needsYou
    litColor: Agents.color
    badgeColor: done ? (Agents.finished.error ? Appearance.m3.errorContainer : Appearance.m3.primary) : Appearance.m3.surfaceContainerHigh
    contentWidth: Math.min(maxText, measure.implicitWidth) + (meta !== "" ? metaText.implicitWidth + 8 : 0)
    Behavior on contentWidth { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    badge: [
        // the task list's progress, around the badge (the timer pill's ring, in Claude's colour)
        CookieRing {
            anchors.fill: parent
            anchors.margins: -2
            visible: opacity > 0.01
            opacity: root.busy && root.progress >= 0 ? 1 : 0
            value: Math.max(0, root.progress)
            thickness: 1.6
            color: Agents.color
            trackColor: "transparent"
            Behavior on value { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Motion.fade } }
        },
        AgentMark {
            anchors.centerIn: parent
            width: 12
            height: 12
            color: Agents.color
            opacity: root.done ? 0 : 1
            scale: root.done ? 0.5 : 1
            spinning: Agents.working && !root.needsYou
            Behavior on opacity { NumberAnimation { duration: Motion.fade } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            SequentialAnimation on scale {
                running: root.needsYou
                loops: Animation.Infinite
                NumberAnimation { to: 1.25; duration: 420; easing.type: Easing.OutCubic }
                NumberAnimation { to: 1; duration: 520; easing.type: Easing.InOutSine }
            }
        },
        Icon {
            anchors.centerIn: parent
            // (the racing details, Geist: the chequered flag, the turn is over)
            code: Agents.finished?.error ? 0xF0026 : Appearance.racing ? 0xF023C : 0xF012C // alert / flag-checkered / check
            font.pixelSize: 11
            color: Agents.finished?.error ? Appearance.m3.error : Appearance.m3.primaryFg
            opacity: root.done ? 1 : 0
            scale: root.done ? 1 : 0.4
            Behavior on opacity { NumberAnimation { duration: Motion.fade } }
            Behavior on scale { NumberAnimation { duration: 320; easing.type: Appearance.geist ? Easing.OutCubic : Easing.OutBack } }
        }
    ]

    // measures the full text for the pill's width (capped at maxText)
    StyledText {
        id: measure
        visible: false
        text: root.label
        font.pixelSize: 11
        font.weight: Font.Medium
    }

    // the text on show: a new one fades in over the old
    property string shown: label
    onLabelChanged: {
        if (Motion.reduceMotion) {
            shown = label;
            return;
        }
        swap.restart();
    }
    SequentialAnimation {
        id: swap
        NumberAnimation { target: labelText; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InQuad }
        ScriptAction { script: root.shown = root.label }
        NumberAnimation { target: labelText; property: "opacity"; to: 1; duration: 160; easing.type: Easing.OutQuad }
    }
    StyledText {
        id: labelText
        anchors.left: parent.left
        anchors.right: metaText.visible ? metaText.left : parent.right
        anchors.rightMargin: metaText.visible ? 8 : 0
        anchors.verticalCenter: parent.verticalCenter
        text: root.shown
        elide: Text.ElideRight
        font.pixelSize: 11
        font.weight: Font.Medium
        color: root.needsYou || root.done ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
    }
    // the turn's clock (and how many agents), quiet, in mono
    StyledText {
        id: metaText
        visible: root.meta !== ""
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: root.meta
        font.family: Appearance.font.mono
        font.pixelSize: 10
        font.features: { "tnum": 1 }
        color: Appearance.m3.outline
    }
}
