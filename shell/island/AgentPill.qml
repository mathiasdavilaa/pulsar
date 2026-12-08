import QtQuick
import qs.config
import qs.components
import qs.services

// The agent satellite (a SatellitePill), the agent's mark on the badge cookie:
//  working   — the mark turns, and it says what the agent does ("Editing
//              Island.qml", from the PreToolUse hook), else "Working"
//  needs you — a permission request waits: the mark pulses, the border lights in
//              the agent's colour, "Needs you"; a click opens the request
//  finished  — the turn ended: the cookie lights with a ✓ (⚠ on an error) and the
//              project with the first line of the agent's last message, for a few
//              seconds (held while hovered; 2 s when you were already looking at
//              its terminal); a click takes you back to that terminal
SatellitePill {
    id: root

    readonly property bool needsYou: Agents.pending.length > 0
    // (shown for its moment even while another session works: then back to that one)
    readonly property bool done: !needsYou && Agents.finished !== null
    // working: what it's doing ("Editing Island.qml"), else "Working"; finished away
    // from its terminal: the project's name first ("shell · All done")
    readonly property string label: needsYou ? "Needs you"
        : done ? (Agents.finished.project && !Agents.finished.quiet ? Agents.finished.project + " · " : "") + Agents.finished.text
        : Agents.activity || "Working"
    readonly property real maxText: done ? 240 : 180 // (what it does changes every moment: kept narrower)

    signal activated // Island decides: the request card, or grow into the agent view
    onClicked: activated()
    // hovering keeps the finished message up
    onContainsMouseChanged: Agents.holdFinished = containsMouse

    lit: needsYou
    litColor: Agents.color
    badgeColor: done ? (Agents.finished.error ? Appearance.m3.errorContainer : Appearance.m3.primary) : Appearance.m3.surfaceContainerHigh
    contentWidth: Math.min(maxText, measure.implicitWidth)
    badge: [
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
            code: Agents.finished?.error ? 0xF0026 : 0xF012C // alert / check
            font.pixelSize: 11
            color: Agents.finished?.error ? Appearance.m3.error : Appearance.m3.primaryFg
            opacity: root.done ? 1 : 0
            scale: root.done ? 1 : 0.4
            Behavior on opacity { NumberAnimation { duration: Motion.fade } }
            Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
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
    StyledText {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        elide: Text.ElideRight
        font.pixelSize: 11
        font.weight: Font.Medium
        color: root.needsYou || root.done ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
    }
}
