pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

// Pulsar's lock screen state (the surfaces are island/LockScreen.qml, a WlSessionLock).
// The password goes through PAM's "login" service (pam_unix), never stored.
//
// Surviving a crash: with ext-session-lock, if the client that locked dies, niri stays
// locked and only a new lock client can let the user in. So while locked a marker file
// sits in $XDG_RUNTIME_DIR (gone at logout and reboot, and named after this shell's
// state folder so test instances never see the real one's), and a Pulsar that starts
// and finds it locks again at once: the service restarts it (Restart=on-failure), and
// the password prompt comes back.
Singleton {
    id: root

    property bool locked: false
    property bool checking: false   // PAM is checking a password
    property string error: ""       // why the last try failed
    property int failures: 0        // in a row; the field shakes on each

    readonly property bool usable: Quickshell.env("QT_QPA_PLATFORM") !== "offscreen"
    readonly property string marker: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/pulsar-locked-"
        + Quickshell.statePath("").split("/").filter(s => s !== "").pop()

    function lock() {
        if (!usable || locked)
            return;
        error = "";
        failures = 0;
        locked = true;
        markerFile.setText(String(Date.now()));
    }

    // a password typed on the lock screen
    function tryUnlock(password) {
        if (!locked || checking || password === "")
            return;
        pending = password;
        error = "";
        checking = true;
        pam.active = true;
    }

    function unlock() {
        locked = false;
        checking = false;
        pending = "";
        Quickshell.execDetached(["rm", "-f", "--", marker]);
    }

    property string pending: ""

    PamContext {
        id: pam
        config: "login"
    }
    // (through Connections: PamContext has C++ methods named onCompleted / onError)
    Connections {
        target: pam
        // PAM asks for the password: give it the one typed, once
        function onPamMessage() {
            if (pam.responseRequired) {
                pam.respond(root.pending);
                root.pending = "";
            }
        }
        function onCompleted(result) {
            root.checking = false;
            root.pending = "";
            if (result === PamResult.Success) {
                root.unlock();
            } else {
                root.failures++;
                root.error = result === PamResult.MaxTries ? "Too many tries, wait a moment" : "Wrong password";
            }
        }
        function onError(err) {
            root.checking = false;
            root.pending = "";
            root.failures++;
            root.error = "Couldn't check the password (" + PamError.toString(err) + ")";
        }
    }

    // locked when the shell went down: lock again
    FileView {
        id: markerFile
        path: root.marker
        printErrors: false
        onLoaded: if (root.usable) root.locked = true
    }
}
