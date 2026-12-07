pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Polkit

// The shell is the polkit authentication agent (nothing else was): when something
// asks for authorization (pkexec, a settings app…), `flow` holds the request and
// the island opens its "auth" view, where the password goes back through
// flow.submit(). Nothing here sees or keeps the password beyond handing it on.
Singleton {
    id: root

    readonly property var flow: agent.flow
    readonly property bool active: agent.isActive && agent.flow !== null
    readonly property bool registered: agent.isRegistered

    PolkitAgent {
        id: agent
    }
}
