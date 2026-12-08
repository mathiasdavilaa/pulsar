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
    property string tokenFile: Quickshell.statePath("spotify.json") // (settable: tests point it at a real sign-in)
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
                if (!me.product)
                    detectPlan();
            } else {
                profile = null;
                if (code !== 401)
                    error = code === 0 ? "Couldn't reach Spotify" : "Spotify answered " + code;
            }
        });
    }

    // ---- the track playing, as Spotify knows it (when the Spotify app plays) ----
    // { id, uri, name, artists, album, image, duration (s), albumUri }
    readonly property bool playingHere: Media.player !== null && /spotify/i.test(Media.player.identity ?? "")
    property var track: null
    property bool liked: false
    function refreshTrack() {
        if (!connected || !playingHere) {
            track = null;
            liked = false;
            return;
        }
        get("/v1/me/player/currently-playing", (code, d) => {
            const i = code === 200 ? d?.item : null;
            if (!i) {
                track = null;
                liked = false;
                return;
            }
            track = {
                id: i.id, uri: i.uri, name: i.name ?? "", artists: (i.artists ?? []).map(a => a.name).join(", "),
                album: i.album?.name ?? "", albumUri: i.album?.uri ?? "",
                image: i.album?.images?.length ? i.album.images[0].url : "", duration: (i.duration_ms ?? 0) / 1000
            };
            get("/v1/me/library/contains?uris=" + encodeURIComponent(i.uri), (c, r) => {
                if (track?.uri === i.uri)
                    liked = c === 200 && Array.isArray(r) && r[0] === true;
            });
        });
    }
    // ♥: into the library or out of it (shown at once, put back if Spotify refuses)
    function toggleLike() {
        if (!track)
            return;
        const uri = track.uri, want = !liked;
        liked = want;
        call(want ? "PUT" : "DELETE", "/v1/me/library?uris=" + encodeURIComponent(uri), null, code => {
            if ((code < 200 || code >= 300) && track?.uri === uri)
                liked = !want;
        });
    }
    // the song changed (or Spotify became the player): ask again, once things settle
    Timer {
        id: trackSettle
        interval: 700
        onTriggered: root.refreshTrack()
    }
    Connections {
        target: Media
        function onTitleChanged() { trackSettle.restart(); }
    }
    onPlayingHereChanged: trackSettle.restart()
    onConnectedChanged: trackSettle.restart()

    // ---- the library (each fetched when a view asks) ----
    property var queue: []      // up next: [{ id, uri, name, artists, image, duration }]
    function fromTrack(i) {
        return { id: i.id, uri: i.uri, name: i.name ?? "", artists: (i.artists ?? []).map(a => a.name).join(", "),
            album: i.album?.name ?? "", image: i.album?.images?.length ? i.album.images[i.album.images.length > 1 ? 1 : 0].url : "",
            duration: (i.duration_ms ?? 0) / 1000 };
    }
    function refreshQueue() {
        get("/v1/me/player/queue", (code, d) => {
            if (code === 200)
                queue = (d?.queue ?? []).filter(i => i && i.type === "track").map(fromTrack);
        });
    }
    property var playlists: []  // [{ id, uri, name, image, owner, count }], "Liked Songs" first
    property var topTracks: []  // the last weeks' most played
    property var topArtists: [] // [{ id, uri, name, image }]
    property var recent: []     // recently played, newest first, each once
    property var results: []    // the last search's tracks
    property string searched: ""
    function imageOf(images, small) {
        if (!images?.length)
            return "";
        return images[small && images.length > 1 ? images.length - 2 : 0].url;
    }
    function refreshPlaylists() {
        get("/v1/me/playlists?limit=50", (code, d) => {
            if (code !== 200)
                return;
            const own = (d?.items ?? []).filter(p => p).map(p => ({
                id: p.id, uri: p.uri, name: p.name ?? "", image: imageOf(p.images, true),
                owner: p.owner?.display_name ?? "", count: p.tracks?.total ?? p.items?.total ?? 0
            }));
            // your saved songs, as a playlist of their own
            const liked = profile ? [{ id: "liked", uri: "spotify:user:" + profile.id + ":collection", name: "Liked Songs", image: "", owner: profile.name, count: -1, liked: true }] : [];
            playlists = liked.concat(own);
        });
    }
    function refreshForYou() {
        get("/v1/me/top/tracks?limit=20&time_range=short_term", (code, d) => {
            if (code === 200)
                topTracks = (d?.items ?? []).filter(i => i).map(fromTrack);
        });
        get("/v1/me/top/artists?limit=12&time_range=short_term", (code, d) => {
            if (code === 200)
                topArtists = (d?.items ?? []).filter(a => a).map(a => ({ id: a.id, uri: a.uri, name: a.name ?? "", image: imageOf(a.images, true) }));
        });
        get("/v1/me/player/recently-played?limit=30", (code, d) => {
            if (code !== 200)
                return;
            const seen = new Set();
            recent = (d?.items ?? []).map(x => x?.track).filter(t => t && !seen.has(t.id) && seen.add(t.id)).map(fromTrack);
        });
    }
    function search(q) {
        q = String(q ?? "").trim();
        searched = q;
        if (!q) {
            results = [];
            return;
        }
        // (Spotify caps a search at 10 results now: 11 or more is "Invalid limit")
        get("/v1/search?type=track&limit=10&q=" + encodeURIComponent(q), (code, d) => {
            if (code === 200 && searched === q)
                results = (d?.tracks?.items ?? []).filter(i => i).map(fromTrack);
        });
    }

    // play: a track (optionally inside its album/playlist), or a whole context (Premium)
    function play(uri, contextUri) {
        const body = contextUri ? (uri ? { context_uri: contextUri, offset: { uri: uri } } : { context_uri: contextUri }) : { uris: [uri] };
        call("PUT", "/v1/me/player/play", body, code => {
            if (code >= 200 && code < 300)
                trackSettle.restart();
        });
    }
    function addToQueue(uri) {
        call("POST", "/v1/me/player/queue?uri=" + encodeURIComponent(uri), null, () => refreshQueue());
    }

    // Premium or not, when /v1/me won't say (Spotify leaves `product` out for apps in
    // development mode, which every user's own app is): ask for something only
    // Premium may do that changes nothing, setting repeat to the state it's already
    // in. Free gets 403 PREMIUM_REQUIRED; Premium gets 2xx, or 404 with nothing
    // playing anywhere.
    function detectPlan() {
        get("/v1/me/player", (code, player) => {
            const state = code === 200 && player?.repeat_state ? player.repeat_state : "off";
            call("PUT", "/v1/me/player/repeat?state=" + state, null, (c, data) => {
                const product = c === 403 && String(data?.error?.reason ?? data?.error?.message ?? "").toUpperCase().includes("PREMIUM") ? "free"
                    : (c >= 200 && c < 300) || c === 404 ? "premium" : "";
                if (profile && product)
                    profile = Object.assign({}, profile, { product: product });
            });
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
