pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Spotify's Web API, through the user's own Spotify app (Settings → Media → Spotify:
// the Client ID) and a PKCE sign-in (assets/spotify.sh). The tokens stay in
// statePath("spotify.json") and never pass through here: every call goes through
// the script, which renews them when they expire. Who's signed in (name, picture,
// country) and whether the account is Premium come from /v1/me, so nothing has to
// be set by hand: Premium unlocks playing things from the shell (playlists, the
// queue), which the API allows only to Premium accounts.
Singleton {
    id: root

    readonly property string clientId: Settings.spotifyClientId.trim()
    readonly property string tokenFile: Quickshell.statePath("spotify.json")
    readonly property string script: Quickshell.shellPath("assets/spotify.sh")
    // where Spotify sends the browser back after signing in (the app must list it)
    readonly property string redirectUri: "http://127.0.0.1:8974/callback"
    readonly property string dashboardUrl: "https://developer.spotify.com/dashboard"

    property var profile: null          // { name, image, product, country, id }
    readonly property bool connected: profile !== null
    readonly property bool premium: profile?.product === "premium"
    property bool signingIn: false
    property bool checked: false        // /v1/me asked at least once
    property string error: ""

    // ---- the API: cb(status, data) with the parsed body (or null) ----
    function call(method, path, body, cb) {
        const p = caller.createObject(root, {
            command: [script, "api", tokenFile, method, path].concat(body ? [JSON.stringify(body)] : [])
        });
        p.done.connect((code, data) => {
            if (cb)
                cb(code, data);
            p.destroy();
        });
        p.running = true;
    }
    function get(path, cb) {
        call("GET", path, null, cb);
    }

    // who's signed in (also the check that a sign-in still works)
    function refreshProfile() {
        get("/v1/me", (code, me) => {
            checked = true;
            if (code === 200 && me) {
                profile = {
                    id: me.id ?? "", name: me.display_name || me.id || "Spotify",
                    image: me.images?.length ? me.images[0].url : "",
                    product: me.product ?? "", country: me.country ?? ""
                };
                error = "";
            } else {
                profile = null;
                if (code !== 401)
                    error = code === 0 ? "Couldn't reach Spotify" : "Spotify answered " + code;
            }
        });
    }

    function signIn() {
        if (signingIn)
            return;
        if (!clientId) {
            error = "Paste your app's Client ID first";
            return;
        }
        error = "";
        signingIn = true;
        login.command = [script, "login", clientId, tokenFile];
        login.running = true;
    }
    function cancelSignIn() {
        login.signal(15);
    }
    function signOut() {
        profile = null;
        Quickshell.execDetached([script, "logout", tokenFile]);
    }
    function openDashboard() {
        Qt.openUrlExternally(dashboardUrl);
    }
    function copyRedirect() {
        Quickshell.execDetached(["wl-copy", redirectUri]);
    }

    Process {
        id: login
        stdout: StdioCollector {
            onStreamFinished: {
                let r = null;
                try {
                    r = JSON.parse(text);
                } catch (e) {}
                root.signingIn = false;
                if (r?.ok) {
                    root.refreshProfile();
                } else {
                    root.error = r?.error ? String(r.error) : "Sign-in stopped";
                }
            }
        }
        onExited: root.signingIn = false
    }

    Component {
        id: caller
        Process {
            id: proc
            signal done(int code, var data)
            stdout: StdioCollector {
                onStreamFinished: {
                    const nl = text.indexOf("\n");
                    const code = parseInt(nl >= 0 ? text.slice(0, nl) : text) || 0;
                    let data = null;
                    try {
                        data = JSON.parse(text.slice(nl + 1));
                    } catch (e) {}
                    proc.done(code, data);
                }
            }
        }
    }

    // signed in from an earlier session: find out who, once the settings are read
    Timer {
        running: Settings.ready && !root.checked
        interval: 1500
        onTriggered: root.refreshProfile()
    }
}
