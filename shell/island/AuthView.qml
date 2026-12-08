import QtQuick
import qs.config
import qs.components
import qs.services

// A system authorization request (the shell is the polkit agent, services/Auth.qml):
// the notch turns into this card. What is asking, for whom, the password field
// (Enter authenticates, Esc cancels), the agent's error on a wrong password, and
// Cancel / Authenticate. The password goes straight to flow.submit().
Item {
    id: root

    readonly property var flow: Auth.flow
    readonly property alias field: pass

    implicitWidth: 460
    implicitHeight: col.implicitHeight

    // fresh field each time it opens
    function reset() {
        pass.text = "";
        pass.forceActiveFocus();
    }
    function submit() {
        if (!flow || pass.text === "")
            return;
        flow.submit(pass.text);
        pass.text = "";
    }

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
                Icon {
                    anchors.centerIn: parent
                    code: 0xF0483 // shield
                    font.pixelSize: 16
                }
            }
            Column {
                anchors.left: badge.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    width: parent.width
                    text: "Authentication required"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Caps {
                    width: parent.width
                    visible: text !== ""
                    text: root.flow?.selectedIdentity ? "As " + String(root.flow.selectedIdentity) : ""
                    elide: Text.ElideRight
                }
            }
        }

        StyledText {
            width: parent.width
            text: root.flow?.message ?? ""
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            color: Appearance.m3.surfaceVariantFg
        }

        // ---- password ----
        Rectangle {
            width: parent.width
            height: 40
            radius: Appearance.round(height)
            color: Appearance.m3.surfaceContainerHigh
            border.width: root.flow?.failed ? 1 : 0
            border.color: Appearance.m3.error
            Icon {
                id: lock
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF033E // lock
                font.pixelSize: 14
                color: Appearance.m3.surfaceVariantFg
            }
            TextInput {
                id: pass
                anchors.left: lock.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                passwordCharacter: "•"
                font.family: Appearance.font.family
                font.pixelSize: Appearance.font.size
                color: Appearance.m3.surfaceFg
                selectionColor: Appearance.m3.secondaryContainer
                onAccepted: root.submit()
                Keys.onEscapePressed: event => {
                    root.flow?.cancelAuthenticationRequest();
                    event.accepted = true;
                }
                StyledText {
                    visible: pass.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: (root.flow?.inputPrompt || "Password").replace(/:\s*$/, "")
                    color: Appearance.m3.outline
                }
            }
        }

        StyledText {
            width: parent.width
            visible: text !== ""
            text: root.flow?.supplementaryMessage ?? ""
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.small
            color: root.flow?.supplementaryIsError ? Appearance.m3.error : Appearance.m3.outline
        }

        Row {
            anchors.right: parent.right
            spacing: 8
            Answer {
                label: "Cancel"
                key: "Esc"
                onClicked: root.flow?.cancelAuthenticationRequest()
            }
            Answer {
                label: "Authenticate"
                key: "Enter"
                lit: true
                onClicked: root.submit()
            }
        }
    }

    component Answer: MouseArea {
        id: ans
        property string label
        property string key: "" // its keyboard shortcut, as a small keycap after the label
        property bool lit: false
        width: ansRow.implicitWidth + 32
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
        Row {
            id: ansRow
            anchors.centerIn: parent
            spacing: 8
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: ans.label
                font.weight: Font.Medium
                color: ans.lit ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
            }
            Keycap {
                visible: ans.key !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: ans.key
                size: 17
                inverted: ans.lit
            }
        }
    }
}
