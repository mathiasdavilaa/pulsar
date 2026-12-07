import QtQuick
import qs.config
import qs.components
import qs.services

// Agents panel (opened from the peek's sparkles button; after references/agentes.png):
// each coding agent with its plan-limit windows (5 hours, weekly, per-model
// weekly…), every window a liquid tube filled to what's left, the % left in
// Geist Mono and when it renews. Data from services/Agents.qml (Claude's own login).
Item {
    id: root

    required property string output

    readonly property int cellW: 150

    implicitWidth: Math.max(420, Agents.list.reduce((w, a) => Math.max(w, a.windows.length * (cellW + 12) - 12), 0))
    implicitHeight: col.implicitHeight

    onVisibleChanged: if (visible) {
        Agents.now = Date.now();
        Agents.refresh();
    }

    Column {
        id: col
        width: parent.width
        spacing: 14

        PanelHeader {
            width: parent.width
            back: true
            output: root.output
            code: 0xF0674 // sparkles
            title: "Agents"
            subtitle: Agents.ready ? (Agents.stale ? "Showing the last numbers" : "Plan limits") : "Waiting for data"
        }

        Rule { width: parent.width }

        Repeater {
            model: Agents.list
            delegate: Column {
                id: agent
                required property var modelData
                width: col.width
                spacing: 12

                // who
                Row {
                    spacing: 10
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        height: 32
                        radius: 16
                        color: Appearance.m3.surfaceContainerHigh
                        Icon {
                            anchors.centerIn: parent
                            code: agent.modelData.code
                            font.pixelSize: 15
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        StyledText {
                            text: agent.modelData.name
                            font.weight: Font.DemiBold
                        }
                        Caps {
                            visible: text !== ""
                            text: agent.modelData.detail
                        }
                    }
                }

                // its windows
                Row {
                    spacing: 12
                    Repeater {
                        model: agent.modelData.windows
                        delegate: Item {
                            id: win
                            required property var modelData
                            width: root.cellW
                            height: tube.height

                            LiquidTube {
                                id: tube
                                width: 40
                                height: 96
                                level: win.modelData.left / 100
                                live: root.visible
                            }
                            Column {
                                anchors.left: tube.right
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Caps { text: win.modelData.label }
                                StyledText {
                                    text: Math.round(win.modelData.left) + "%"
                                    font.family: Appearance.font.mono
                                    font.pixelSize: 26
                                    font.weight: Font.DemiBold
                                    color: tube.low ? Appearance.m3.error : Appearance.m3.surfaceFg
                                }
                                StyledText {
                                    text: "left"
                                    font.pixelSize: Appearance.font.small
                                    color: Appearance.m3.surfaceVariantFg
                                }
                                StyledText {
                                    visible: text !== ""
                                    topPadding: 4
                                    text: win.modelData.note
                                    font.family: Appearance.font.mono
                                    font.pixelSize: 11
                                    color: Appearance.m3.outline
                                }
                            }
                        }
                    }
                }
            }
        }

        Rule {
            width: parent.width
            visible: !Agents.signedIn || !Agents.ready // only with something below it
        }

        // ---- the account, only when something is missing: install it, or sign in.
        // Signed in, it all connects on its own and nothing shows here (the connection
        // status and disconnecting live in the settings app, later) ----
        Item {
            visible: !Agents.signedIn
            width: parent.width
            height: 40
            Rectangle {
                id: linkBadge
                anchors.verticalCenter: parent.verticalCenter
                width: 32
                height: 32
                radius: 16
                color: Appearance.m3.surfaceContainerHigh
                Icon {
                    anchors.centerIn: parent
                    code: 0xF0337 // link
                    font.pixelSize: 14
                }
            }
            Column {
                anchors.left: linkBadge.right
                anchors.leftMargin: 10
                anchors.right: actionBtn.visible ? actionBtn.left : parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    text: "Claude Code"
                    font.weight: Font.DemiBold
                }
                Caps {
                    width: parent.width
                    text: Agents.installed ? "Not signed in" : "Not installed"
                    elide: Text.ElideRight
                }
            }
            // only when something is missing: install it, or sign in
            MouseArea {
                id: actionBtn
                visible: !Agents.signedIn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: actionText.implicitWidth + 32
                height: 34
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Agents.installed ? Agents.signIn() : Agents.openTerminal()
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: actionBtn.containsMouse ? Appearance.color.accentHover : Appearance.m3.primary
                }
                StyledText {
                    id: actionText
                    anchors.centerIn: parent
                    text: Agents.installed ? "Sign in" : "Open terminal"
                    font.weight: Font.Medium
                    color: Appearance.m3.primaryFg
                }
            }
        }
        StyledText {
            visible: !Agents.signedIn
            width: parent.width
            wrapMode: Text.Wrap
            text: !Agents.installed
                ? "Install Claude Code (on NixOS, the claude-code package), then sign in. Once you're signed in the shell connects on its own: the Working pill, permission requests in the island and your plan usage."
                : "Sign in to your Claude account (Sign in opens Claude Code, which walks you through it). The shell then connects on its own: the Working pill, permission requests in the island and your plan usage."
            font.pixelSize: Appearance.font.small
            color: Appearance.m3.surfaceVariantFg
        }

        // signed in, but plan usage was turned down (or is still loading)
        Item {
            visible: Agents.signedIn && !Agents.ready
            width: parent.width
            height: 34
            StyledText {
                anchors.left: parent.left
                anchors.right: usageBtn.visible ? usageBtn.left : parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: !Agents.usageAllowed ? "Plan usage is off"
                    : Agents.lastError === "rate-limited" ? "Anthropic is rate-limiting usage checks · retrying in " + Math.max(1, Math.ceil((Agents.nextTryAt - Agents.now) / 60000)) + " min"
                    : Agents.lastError === "unauthorized" ? "Claude's login needs a refresh: it renews next time you use Claude Code"
                    : Agents.lastError !== "" ? "Couldn't reach Anthropic · retrying in a few minutes"
                    : "Loading usage…"
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.small
                color: Appearance.m3.surfaceVariantFg
            }
            MouseArea {
                id: usageBtn
                visible: !Agents.usageAllowed
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: usageText.implicitWidth + 32
                height: 34
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Agents.allowUsage()
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: usageBtn.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
                }
                StyledText {
                    id: usageText
                    anchors.centerIn: parent
                    text: "Show my plan usage"
                    font.weight: Font.Medium
                }
            }
        }
    }
}
