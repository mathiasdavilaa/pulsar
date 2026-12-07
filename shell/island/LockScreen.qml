import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Pulsar's lock screen (services/Lock.qml holds the state and checks the password).
// One WlSessionLock for the whole session; niri gives every monitor its own surface,
// showing a LockFace. (niri refuses screenshots while locked: look at LockFace
// offscreen instead.)
WlSessionLock {
    id: lock
    locked: Lock.locked

    WlSessionLockSurface {
        color: "black"

        LockFace {
            id: face
            anchors.fill: parent
        }

        // typing at once, on whichever monitor has the keyboard
        Component.onCompleted: face.focusField()
    }
}
