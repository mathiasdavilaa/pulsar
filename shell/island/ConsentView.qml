import QtQuick
import qs.config
import qs.components
import qs.services

// Asked once, when the shell finds you signed in to a Claude account: may it use
// that login to show your plan usage? Until you say yes it never opens the
// credentials file (it only saw that it exists). Either answer is remembered;
// the agents panel can turn it on later.
Item {
    id: root

    implicitWidth: 470
    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: 12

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
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    text: "Claude account found"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Caps { text: "Use it in the shell?" }
            }
        }

        StyledText {
            width: parent.width
            wrapMode: Text.Wrap
            text: "The shell can show your plan usage and limits in the agents panel and the peek. To do that it reads Claude Code's login and asks Anthropic for your usage; it keeps nothing and sends it nowhere else. The Working pill and permission requests work either way."
            color: Appearance.m3.surfaceVariantFg
        }

        Row {
            anchors.right: parent.right
            spacing: 8
            Answer {
                label: "Not now"
                onClicked: Agents.declineUsage()
            }
            Answer {
                label: "Use it"
                lit: true
                onClicked: Agents.allowUsage()
            }
        }
    }

    component Answer: MouseArea {
        id: ans
        property string label
        property bool lit: false
        width: ansText.implicitWidth + 32
        height: 36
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
