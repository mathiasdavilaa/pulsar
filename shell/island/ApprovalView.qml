import QtQuick
import qs.config
import qs.components
import qs.services

// A coding agent asking permission (Claude Code's PermissionRequest hook): the
// notch turns into this card. What the agent wants to do, in which project, the
// command / file / URL in Geist Mono, and three answers: Allow (lit), Deny, or
// Terminal (no decision here: Claude Code asks in the terminal as usual). Several
// requests queue up; the oldest shows first.
Item {
    id: root

    readonly property var req: Agents.pending.length > 0 ? Agents.pending[0] : null
    // ---- a question (AskUserQuestion): answered here, one question at a time ----
    readonly property var questions: req?.tool === "AskUserQuestion" && Array.isArray(req.input?.questions) ? req.input.questions : []
    readonly property bool asking: questions.length > 0
    property int step: 0                 // the question on show
    property var answers: ({})           // question text → the picked label(s)
    property var chosen: []              // the current question's picks (several allowed)
    readonly property var question: asking ? questions[Math.min(step, questions.length - 1)] : null
    readonly property bool multi: question?.multiSelect === true
    onReqChanged: {
        step = 0;
        answers = {};
        chosen = [];
    }
    // a label clicked (or, with several allowed, Done: null): on to the next question,
    // or every answer back to Claude Code
    function pick(label) {
        if (multi && label !== null) {
            chosen = chosen.includes(label) ? chosen.filter(l => l !== label) : chosen.concat([label]);
            return;
        }
        const a = Object.assign({}, answers);
        a[question.question] = label !== null ? label : chosen.join(", ");
        answers = a;
        chosen = [];
        if (step + 1 < questions.length) {
            step++;
            return;
        }
        Agents.answer(req.id, JSON.stringify({ answers: a }));
    }

    readonly property string detail: !req ? "" : asking ? String(question?.question ?? "") : Agents.summary(req)

    implicitWidth: 500
    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: 12

        // ---- who wants what ----
        Item {
            width: parent.width
            height: 40
            Rectangle {
                id: badge
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                height: 36
                radius: Appearance.corner(18)
                color: Appearance.m3.surfaceContainerHigh
                AgentMark {
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    color: Agents.color
                }
            }
            Column {
                anchors.left: badge.right
                anchors.leftMargin: 12
                anchors.right: count.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    width: parent.width
                    text: root.req ? "Claude wants to " + Agents.action(root.req) : ""
                    elide: Text.ElideRight
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Caps {
                    width: parent.width
                    visible: text !== ""
                    text: root.req?.cwd ? root.req.cwd.split("/").filter(s => s).pop() ?? "" : ""
                    elide: Text.ElideRight
                }
            }
            Caps {
                id: count
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.asking ? root.questions.length > 1 : Agents.pending.length > 1
                text: root.asking ? "Question " + (root.step + 1) + " of " + root.questions.length : "1 of " + Agents.pending.length
                color: Appearance.m3.outline
            }
        }

        // ---- the command / file / URL ----
        Rectangle {
            width: parent.width
            height: Math.min(detailText.implicitHeight, 6 * 17) + 24
            visible: root.detail !== ""
            radius: Appearance.corner(16)
            color: Appearance.m3.surfaceContainer
            // a fine border, as Geist draws its cards
            border.width: Appearance.geist ? 1 : 0
            border.color: Appearance.m3.outlineVariant
            clip: true
            StyledText {
                id: detailText
                x: 14
                y: 12
                width: parent.width - 28
                text: root.detail
                // a command or a path in mono, broken anywhere; writing (a question, a plan)
                // in the text font, broken at words
                readonly property bool prose: root.req ? Agents.prose(root.req) : false
                wrapMode: prose ? Text.Wrap : Text.WrapAnywhere
                maximumLineCount: 6
                elide: Text.ElideRight
                font.family: prose ? Appearance.font.family : Appearance.font.mono
                font.pixelSize: prose ? 13 : 12
                lineHeight: 1.15
            }
        }

        // ---- a question's options: a click answers (or, with several allowed, picks) ----
        Flow {
            visible: root.asking
            width: parent.width
            spacing: 8
            Repeater {
                model: root.question?.options ?? []
                delegate: Answer {
                    required property var modelData
                    label: modelData.label ?? ""
                    lit: root.multi && root.chosen.includes(label)
                    onClicked: root.pick(label)
                }
            }
        }

        // ---- answers ----
        Row {
            anchors.right: parent.right
            spacing: 8
            // no decision here: Claude Code asks in the terminal, and its window comes up
            Answer {
                label: "Terminal"
                onClicked: {
                    const req = root.req;
                    Agents.answer(req.id, "terminal");
                    Agents.goTo(Agents.pidsOf(req));
                }
            }
            // a question: Done sends the picks (several allowed)
            Answer {
                visible: root.asking && root.multi
                label: "Done"
                lit: root.chosen.length > 0
                enabled: root.chosen.length > 0
                onClicked: root.pick(null)
            }
            Answer {
                visible: !root.asking
                label: "Deny"
                onClicked: Agents.answer(root.req.id, "deny")
            }
            Answer {
                visible: !root.asking
                label: "Allow"
                lit: true
                onClicked: Agents.answer(root.req.id, "allow")
            }
        }
    }

    component Answer: MouseArea {
        id: ans
        property string label
        property bool lit: false
        width: ansText.implicitWidth + 32
        height: 36
        enabled: root.req !== null
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: Appearance.round(height)
            color: ans.lit ? (ans.containsMouse ? Appearance.color.accentHover : Appearance.m3.primary)
                : ans.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }
        StyledText {
            id: ansText
            anchors.centerIn: parent
            text: ans.label
            font.weight: Font.Medium
            color: ans.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
        }
    }
}
