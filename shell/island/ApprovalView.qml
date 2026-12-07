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
    readonly property string detail: req ? Agents.summary(req) : ""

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
                radius: 18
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
                visible: Agents.pending.length > 1
                text: "1 of " + Agents.pending.length
                color: Appearance.m3.outline
            }
        }

        // ---- the command / file / URL ----
        Rectangle {
            width: parent.width
            height: Math.min(detailText.implicitHeight, 6 * 17) + 24
            visible: root.detail !== ""
            radius: 16
            color: Appearance.m3.surfaceContainer
            clip: true
            StyledText {
                id: detailText
                x: 14
                y: 12
                width: parent.width - 28
                text: root.detail
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 6
                elide: Text.ElideRight
                font.family: Appearance.font.mono
                font.pixelSize: 12
                lineHeight: 1.15
            }
        }

        // ---- answers ----
        Row {
            anchors.right: parent.right
            spacing: 8
            Answer {
                label: "Terminal"
                onClicked: Agents.answer(root.req.id, "terminal")
            }
            Answer {
                label: "Deny"
                onClicked: Agents.answer(root.req.id, "deny")
            }
            Answer {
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
            radius: height / 2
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
