import QtQuick
import qs.config
import qs.components
import qs.services

// Agents panel (opened from the peek's sparkles button), in the panels' look (like
// power and sound). On the left the plan limits as liquid tubes (what's left, the
// figure, when it renews); on the right the sessions at work as pill rows (the
// project, what it's doing, the turn's clock; a click takes you to its terminal), a
// request waiting on you lit on top, the last turn that ended under them. Account
// states (install, sign in, plan usage off) as a row with its action. Data from
// services/Agents.qml.
Item {
    id: root

    required property string output

    readonly property int gap: 8
    readonly property var usage: Agents.list.length ? Agents.list[0].windows : []
    // sessions show whenever there is one, signed in or not
    readonly property bool hasSessions: Agents.signedIn || Agents.active.length > 0 || Agents.pending.length > 0 || Agents.finished !== null

    implicitWidth: 560
    implicitHeight: col.implicitHeight

    onVisibleChanged: if (visible) {
        Agents.now = Date.now();
        Agents.tick = Date.now();
        Agents.refresh();
    }

    Column {
        id: col
        width: parent.width
        spacing: 12

        PanelHeader {
            width: parent.width
            back: true
            output: root.output
            code: 0xF0674 // sparkles
            title: "Agents"
            subtitle: Agents.pending.length > 0 ? "Needs you"
                : Agents.active.length > 1 ? Agents.active.length + " at work"
                : Agents.working ? "At work"
                : !Agents.signedIn ? "Not connected" : "Resting"
        }

        // ================= the plan's tubes (left) and the sessions (right) =================
        Row {
            id: body
            width: parent.width
            spacing: 20
            visible: root.usage.length > 0 || root.hasSessions // (not the children's `visible`: inside a hidden row they never are)

            // each limit window as a liquid tube filled to what's left, the figure,
            // its name and when it renews underneath
            Column {
                id: tubes
                visible: root.usage.length > 0
                spacing: 10
                Caps { text: "Plan limits" }
                Row {
                    spacing: 12
                    Repeater {
                        model: root.usage
                        delegate: Column {
                            id: cell
                            required property var modelData
                            width: 66
                            spacing: 4
                            LiquidTube {
                                id: tube
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 40
                                height: 124
                                level: cell.modelData.left / 100
                                live: root.visible
                            }
                            Item { width: 1; height: 4 }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Math.round(cell.modelData.left) + "%"
                                font.family: Appearance.font.mono
                                font.pixelSize: 20
                                font.weight: Font.DemiBold
                                color: tube.low ? Appearance.m3.error : Appearance.m3.surfaceFg
                            }
                            Caps {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: cell.modelData.label
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: text !== ""
                                text: cell.modelData.note
                                font.family: Appearance.font.mono
                                font.pixelSize: 10
                                color: Appearance.m3.outline
                            }
                        }
                    }
                }
            }

            Column {
                id: sessions
                visible: root.hasSessions
                width: body.width - (root.usage.length > 0 ? tubes.width + body.spacing : 0)
                spacing: 10
                Caps { text: "Sessions" }
                Column {
                    width: parent.width
                    spacing: root.gap

                    // a request waiting on you: lit, on top; a click opens it
                    PillRow {
                        visible: Agents.pending.length > 0
                        current: true
                        code: 0xF0026 // alert
                        title: "Needs you"
                        subtitle: Agents.pending.length ? Agents.action(Agents.pending[0]) + " · " + (Agents.summary(Agents.pending[0]).split("\n")[0] || Agents.project(Agents.pending[0].cwd)) : ""
                        onClicked: ShellState.open(root.output, "approval")
                        TextPill {
                            anchors.verticalCenter: parent.verticalCenter
                            lit: true
                            text: "Review"
                            onClicked: ShellState.open(root.output, "approval")
                        }
                    }

                    // each session at work, newest first
                    Repeater {
                        model: Agents.active
                        delegate: PillRow {
                            id: sess
                            required property var modelData
                            title: Agents.project(modelData.cwd) || "Claude"
                            subtitle: modelData.activity || "Working"
                            // its terminal, when the shell can tell which window it is
                            readonly property bool reachable: Agents.windowOf(modelData.pids) !== null
                            onClicked: if (Agents.goTo(modelData.pids)) ShellState.collapse()
                            iconItem: AgentMark {
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                color: Agents.color
                                spinning: root.visible
                            }
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Agents.elapsed(sess.modelData.since)
                                    font.family: Appearance.font.mono
                                    font.pixelSize: 12
                                    font.features: { "tnum": 1 }
                                    color: Appearance.m3.surfaceVariantFg
                                }
                                Icon {
                                    visible: sess.reachable
                                    anchors.verticalCenter: parent.verticalCenter
                                    code: 0xF0142 // chevron-right
                                    font.pixelSize: 14
                                    color: Appearance.m3.outline
                                }
                            }
                        }
                    }

                    // the last turn that ended
                    PillRow {
                        visible: Agents.finished !== null
                        code: Agents.finished?.error ? 0xF0026 : 0xF012C // alert / check
                        title: Agents.finished ? (Agents.finished.project || "Claude") + (Agents.finished.error ? " · stopped" : " · done") : ""
                        subtitle: Agents.finished?.text ?? ""
                        onClicked: if (Agents.finished && Agents.goTo(Agents.finished.pids)) ShellState.collapse()
                    }

                    // nothing at all
                    PillRow {
                        visible: Agents.active.length === 0 && Agents.pending.length === 0 && Agents.finished === null
                        dimmed: true
                        code: 0xF04B2 // sleep
                        title: "Nothing running"
                        subtitle: Agents.connected ? "The pill shows up when Claude starts working" : "Connecting to Claude Code…"
                    }
                }
            }
        }

        // why there are no numbers (still loading, rate-limited, plan usage off)
        PillRow {
            visible: Agents.signedIn && root.usage.length === 0
            dimmed: Agents.usageAllowed
            code: 0xF0954
            title: !Agents.usageAllowed ? "Plan usage is off" : "Plan limits"
            subtitle: !Agents.usageAllowed ? "Your 5-hour and weekly limits, from your login"
                : Agents.lastError === "rate-limited" ? "Rate-limited · retrying in " + Math.max(1, Math.ceil((Agents.nextTryAt - Agents.now) / 60000)) + " min"
                : Agents.lastError === "unauthorized" ? "The login renews next time you use Claude Code"
                : Agents.lastError !== "" ? "Couldn't reach Anthropic · retrying soon"
                : "Loading…"
            TextPill {
                visible: !Agents.usageAllowed
                anchors.verticalCenter: parent.verticalCenter
                text: "Show"
                onClicked: Agents.allowUsage()
            }
        }

        // ================= the account, only when something is missing =================
        PillRow {
            visible: !Agents.signedIn
            code: 0xF0337 // link
            title: "Claude Code"
            subtitle: Agents.installed ? "Not signed in" : "Not installed"
            TextPill {
                anchors.verticalCenter: parent.verticalCenter
                lit: true
                text: Agents.installed ? "Sign in" : "Open terminal"
                onClicked: Agents.installed ? Agents.signIn() : Agents.openTerminal()
            }
        }
        StyledText {
            visible: !Agents.signedIn
            width: parent.width
            leftPadding: 4
            rightPadding: 4
            wrapMode: Text.Wrap
            text: !Agents.installed
                ? "Install Claude Code (on NixOS, the claude-code package), then sign in. Once you're signed in the shell connects on its own: the pill, permission requests in the island and your plan usage."
                : "Sign in to your Claude account (Sign in opens Claude Code, which walks you through it). The shell then connects on its own: the pill, permission requests in the island and your plan usage."
            font.pixelSize: Appearance.font.small
            color: Appearance.m3.surfaceVariantFg
        }
    }
}
