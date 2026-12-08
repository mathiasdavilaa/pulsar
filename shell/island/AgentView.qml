import QtQuick
import qs.config
import qs.components
import qs.services

// What the agent pill grows into when clicked (like the media pill into MediaView):
// the task's progress when the session keeps a task list (Claude Code's
// TodoWrite / TaskCreate / TaskUpdate, via the PostToolUse hook): a bar and the
// steps, done ones ticked and struck, the current one lit with what it's doing;
// otherwise the plan usage, the agents panel's tubes lying down (a trial).
Item {
    id: root

    readonly property var tasks: Agents.tasks
    readonly property var items: tasks?.items ?? []
    readonly property int doneCount: items.filter(t => t.status === "completed").length
    readonly property var usage: Agents.list.length ? Agents.list[0].windows : []
    readonly property int rowH: 30
    readonly property int maxRows: 7

    implicitWidth: 420
    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: 12

        // ---- who, where, how far ----
        Item {
            width: parent.width
            height: 36
            Cookie {
                id: badge
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                amplitude: 0.1
                color: Appearance.m3.surfaceContainerHigh
                AgentMark {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    color: Agents.color
                    spinning: Agents.working
                }
            }
            Column {
                anchors.left: badge.right
                anchors.leftMargin: 12
                anchors.right: figure.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    text: "Claude"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Caps {
                    width: parent.width
                    elide: Text.ElideRight
                    text: {
                        const parts = [];
                        const project = (root.tasks?.cwd ?? "").split("/").filter(s => s).pop();
                        if (project)
                            parts.push(project);
                        parts.push(root.items.length ? root.doneCount + " of " + root.items.length + " done"
                            : Agents.working ? "working" : "plan usage");
                        return parts.join(" · ");
                    }
                }
            }
            StyledText {
                id: figure
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.items.length > 0
                text: Math.round(root.doneCount / Math.max(1, root.items.length) * 100) + "%"
                font.family: Appearance.font.mono
                font.pixelSize: 24
                font.weight: Font.DemiBold
            }
        }

        // ================= the task's progress =================
        Meter {
            visible: root.items.length > 0
            width: parent.width
            implicitHeight: 6
            value: root.doneCount / Math.max(1, root.items.length)
        }

        Flickable {
            visible: root.items.length > 0
            width: parent.width
            height: Math.min(root.items.length, root.maxRows) * root.rowH
            contentHeight: steps.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: steps
                width: parent.width
                Repeater {
                    model: root.items.length
                    delegate: Item {
                        id: step
                        required property int index
                        readonly property var t: root.items[index] ?? {}
                        readonly property bool done: t.status === "completed"
                        readonly property bool now: t.status === "in_progress"
                        width: steps.width
                        height: root.rowH

                        // the state mark: a lit ✓ cookie, a turning ring, or an empty circle
                        Item {
                            id: mark
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18
                            height: 18
                            Cookie {
                                anchors.fill: parent
                                visible: step.done
                                amplitude: 0.1
                                color: Appearance.m3.primary
                                Icon {
                                    anchors.centerIn: parent
                                    code: 0xF012C // check
                                    font.pixelSize: 11
                                    color: Appearance.m3.primaryFg
                                }
                            }
                            CookieRing {
                                anchors.fill: parent
                                visible: step.now
                                value: 0.3
                                thickness: 2.2
                                color: Agents.color
                                RotationAnimation on rotation {
                                    running: step.now && root.visible
                                    loops: Animation.Infinite
                                    from: 0
                                    to: 360
                                    duration: 1600
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                visible: !step.done && !step.now
                                radius: Appearance.round(width)
                                color: "transparent"
                                border.width: 1.5
                                border.color: Appearance.m3.outline
                            }
                        }
                        StyledText {
                            anchors.left: mark.right
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: step.now ? (step.t.active || step.t.text) : step.t.text
                            elide: Text.ElideRight
                            font.strikeout: step.done
                            font.weight: step.now ? Font.Medium : Font.Normal
                            color: step.done ? Appearance.m3.outline : step.now ? Appearance.m3.surfaceFg : Appearance.m3.surfaceVariantFg
                        }
                    }
                }
            }
        }

        // ================= no task list: the plan usage, as tubes lying down =================
        // (a trial: the panel's liquid tubes on their side, filling from the left; the
        // name before, the figure and when it renews after)
        Repeater {
            model: root.items.length === 0 ? root.usage : []
            delegate: Item {
                id: win
                required property var modelData
                width: col.width
                height: 30
                Caps {
                    id: winName
                    width: 64
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.modelData.label
                    elide: Text.ElideRight
                }
                // the tube, turned a quarter: its bottom (where the liquid settles) on the left
                Item {
                    id: lying
                    anchors.left: winName.right
                    anchors.leftMargin: 8
                    anchors.right: figures.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    height: 22
                    LiquidTube {
                        id: tube
                        anchors.centerIn: parent
                        width: lying.height
                        height: lying.width
                        radius: Appearance.round(lying.height)
                        rotation: 90
                        level: win.modelData.left / 100
                        live: root.visible
                    }
                }
                Row {
                    id: figures
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    StyledText {
                        anchors.baseline: pct.baseline
                        visible: text !== ""
                        text: win.modelData.note
                        font.family: Appearance.font.mono
                        font.pixelSize: 10
                        color: Appearance.m3.outline
                    }
                    StyledText {
                        id: pct
                        width: 44
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(win.modelData.left) + "%"
                        font.family: Appearance.font.mono
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        color: tube.low ? Appearance.m3.error : Appearance.m3.surfaceFg
                    }
                }
            }
        }
        StyledText {
            visible: root.items.length === 0 && root.usage.length === 0
            text: "No task list or plan usage yet"
            color: Appearance.m3.outline
        }
    }
}
