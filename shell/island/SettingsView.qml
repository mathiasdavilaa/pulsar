import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The settings app, opened from the cog in the control center's calendar corner
// (or `pulsar call settings`). A list of pages on the left, the page on the right;
// every change applies at once and is saved (config/Settings.qml → settings.json).
Item {
    id: root

    required property string output

    property string page: "general"
    readonly property var pages: [
        { key: "general", label: "General", code: 0xF062E },        // tune
        { key: "island", label: "Island", code: 0xF10A9 },          // dock-top
        { key: "workspaces", label: "Workspaces", code: 0xF0570 }, // view-grid
        { key: "motion", label: "Motion", code: 0xF046E },          // run-fast
        { key: "notifications", label: "Notifications", code: 0xF009A },
        { key: "media", label: "Media", code: 0xF075A },            // music
        { key: "launcher", label: "Launcher", code: 0xF003B },      // apps
        { key: "wallpaper", label: "Wallpaper", code: 0xF02E9 },    // image
        { key: "agents", label: "Agents", code: 0xF0674 },          // sparkles
        // pages with nothing working yet: listed as "soon"
        { key: "display", label: "Display", code: 0xF0379, soon: true }, // monitor
        { key: "power", label: "Power & idle", code: 0xF0425, soon: true },
        { key: "shortcuts", label: "Shortcuts", code: 0xF030C, soon: true }, // keyboard
        { key: "about", label: "About", code: 0xF02FC }             // information
    ]
    readonly property int sideW: 176
    readonly property int gap: 14

    implicitWidth: 760
    implicitHeight: 500

    onPageChanged: {
        flick.contentY = 0;
        // signed in elsewhere meanwhile (another copy, a terminal): find out
        if (page === "media" && !Spotify.connected && !Spotify.signingIn)
            Spotify.refreshProfile();
    }
    onVisibleChanged: if (!visible) {
        page = "general";
        wsOutput = output;
    }

    // a page asked for from outside (the launcher's ">settings" rows)
    Connections {
        target: ShellState
        function onSettingsPageChanged() {
            if (ShellState.settingsPage !== "")
                root.page = ShellState.settingsPage; // (each monitor's settings app takes it; not cleared here)
        }
    }

    // the Workspaces page: the connected monitors, and whose names it shows (the one
    // the settings opened on, at first)
    readonly property var monitors: Quickshell.screens.map(s => s.name)
    property string wsOutput: output

    // ================= the pages list =================
    Column {
        id: side
        width: root.sideW
        spacing: 2

        Row {
            spacing: 10
            bottomPadding: 8
            BackButton {
                anchors.verticalCenter: parent.verticalCenter
                output: root.output
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Settings"
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }
        }

        Repeater {
            model: root.pages
            delegate: MouseArea {
                id: entry
                required property var modelData
                readonly property bool selected: root.page === modelData.key
                width: side.width
                height: 34
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.page = modelData.key

                Rectangle {
                    anchors.fill: parent
                    radius: Appearance.round(height)
                    color: entry.selected ? Appearance.m3.primary
                        : entry.containsMouse ? Appearance.m3.surfaceContainerHigh : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fade } }
                }
                Icon {
                    id: entryIcon
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    code: entry.modelData.code
                    font.pixelSize: 16
                    color: entry.selected ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg
                }
                StyledText {
                    anchors.left: entryIcon.right
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.label
                    font.weight: entry.selected ? Font.Medium : Font.Normal
                    color: entry.selected ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
                }
                SoonTag {
                    visible: entry.modelData.soon ?? false
                    anchors.right: parent.right
                    anchors.rightMargin: (parent.height - height) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    lit: entry.selected
                }
            }
        }
    }

    // ================= the page =================
    Flickable {
        id: flick
        anchors.left: side.right
        anchors.leftMargin: root.gap + 6
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        contentHeight: pageCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: pageCol
            width: flick.width
            spacing: 18

            // ---------------- general ----------------
            Page {
                key: "general"
                title: "General"
                subtitle: "How Pulsar looks and behaves"
                Group {
                    title: "Look"
                    // the design style: Pulsar's own shapes, or a trial of Vercel's Geist
                    SRow {
                        title: "Design style"
                        hint: Appearance.geist ? "Vercel's Geist: its grays, small corners, circles, blue for what's on" : "Pulsar's pills, cookies and round cards"
                        Segmented {
                            current: Settings.designStyle
                            model: [{ key: "pulsar", label: "Pulsar" }, { key: "geist", label: "Geist" }]
                            onPicked: k => Settings.designStyle = k
                        }
                    }
                    SRow {
                        enabled: !Appearance.geist
                        opacity: enabled ? 1 : 0.4
                        title: "Colors"
                        hint: "Tracing's black, or matugen's palette from your wallpaper"
                        Segmented {
                            current: Appearance.theme
                            model: [{ key: "tracing", label: "Tracing" }, { key: "matugen", label: "Matugen" }]
                            onPicked: k => Appearance.theme = k
                        }
                    }
                    // the wallpaper palette (shell and apps alike); only meaningful in that theme
                    SRow {
                        enabled: Appearance.theme === "matugen"
                        opacity: enabled ? 1 : 0.4
                        title: "Intensity"
                        hint: "How strongly the palette takes the wallpaper's colors"
                        Segmented {
                            current: Settings.desktopScheme
                            model: [{ key: "tonal-spot", label: "Soft" }, { key: "vibrant", label: "Vivid" }, { key: "expressive", label: "Playful" }]
                            onPicked: k => Settings.desktopScheme = k
                        }
                    }
                    SRow {
                        enabled: Appearance.theme === "matugen"
                        opacity: enabled ? 1 : 0.4
                        title: "Accent"
                        hint: "The wallpaper's own color, or Material's softer pastel"
                        Segmented {
                            current: Settings.accentStyle
                            model: [{ key: "wallpaper", label: "Wallpaper" }, { key: "material", label: "Pastel" }]
                            onPicked: k => Settings.accentStyle = k
                        }
                    }
                    SRow {
                        enabled: Appearance.theme === "matugen"
                        opacity: enabled ? 1 : 0.4
                        title: "Pure black (OLED)"
                        hint: "The background goes fully black; only the elements keep the colors"
                        Toggle {
                            checked: Settings.oledBlack
                            onToggled: Settings.oledBlack = !Settings.oledBlack
                        }
                    }
                    SRow {
                        title: "Color the desktop too"
                        hint: "kitty, niri, GTK, Zed, Vesktop and fish follow these colors (matugen)"
                        Toggle {
                            checked: Settings.systemColors
                            onToggled: Settings.systemColors = !Settings.systemColors
                        }
                    }
                    SRow { soon: true; title: "Accent color"; hint: "A hue for lit things, over Tracing's monochrome" }
                    SRow { soon: true; title: "Font and size"; hint: "The interface font and its scale" }
                }
                Group {
                    title: "Region"
                    SRow { soon: true; title: "Language"; hint: "The interface is in English for now" }
                }
                Group {
                    title: "Clock"
                    SRow {
                        title: "24-hour clock"
                        hint: Appearance.locale.toString(new Date(), Settings.timeFormat) + " in the notch"
                        Toggle {
                            checked: Settings.clock24h
                            onToggled: Settings.clock24h = !Settings.clock24h
                        }
                    }
                    SRow {
                        title: "Week starts on"
                        hint: "In the calendars"
                        Segmented {
                            current: String(Settings.weekStart)
                            model: [{ key: "-1", label: "Auto" }, { key: "0", label: "Sun" }, { key: "1", label: "Mon" }]
                            onPicked: k => Settings.weekStart = Number(k)
                        }
                    }
                    SRow { soon: true; title: "Weather"; hint: "Your city and units, for the clock and the peek" }
                }
                Group {
                    title: "Pomodoro"
                    SRow {
                        title: "Focus"
                        hint: "Each focus session"
                        Segmented {
                            current: String(Settings.pomoFocus)
                            model: [15, 25, 30, 45, 50].map(m => ({ key: String(m), label: m + "m" }))
                            onPicked: k => Settings.pomoFocus = Number(k)
                        }
                    }
                    SRow {
                        title: "Short break"
                        hint: "Between focus sessions"
                        Segmented {
                            current: String(Settings.pomoShort)
                            model: [3, 5, 10].map(m => ({ key: String(m), label: m + "m" }))
                            onPicked: k => Settings.pomoShort = Number(k)
                        }
                    }
                    SRow {
                        title: "Long break"
                        hint: "After every few focus sessions"
                        Segmented {
                            current: String(Settings.pomoLong)
                            model: [10, 15, 20, 30].map(m => ({ key: String(m), label: m + "m" }))
                            onPicked: k => Settings.pomoLong = Number(k)
                        }
                    }
                    SRow {
                        title: "Long break every"
                        hint: "Focus sessions before a long break"
                        Segmented {
                            current: String(Settings.pomoEvery)
                            model: [2, 3, 4, 5, 6].map(m => ({ key: String(m), label: String(m) }))
                            onPicked: k => Settings.pomoEvery = Number(k)
                        }
                    }
                }
                Group {
                    title: "Apps"
                    SRow {
                        title: "Terminal"
                        hint: "Runs terminal apps from the launcher, and Claude's sign-in"
                        Field {
                            width: 150
                            text: Settings.terminal
                            placeholder: "kitty"
                            onCommitted: t => Settings.terminal = t || "kitty"
                        }
                    }
                }
            }

            // ---------------- island ----------------
            Page {
                key: "island"
                title: "Island"
                subtitle: "The notch and the pills beside it"
                Group {
                    title: "Notch"
                    SRow {
                        title: "Height"
                        hint: "The closed notch"
                        Segmented {
                            current: String(Settings.notchHeight)
                            model: [26, 28, 30, 32, 34].map(n => ({ key: String(n), label: String(n) }))
                            onPicked: k => Settings.notchHeight = Number(k)
                        }
                    }
                    SRow {
                        title: "Peek on hover"
                        hint: "How long the pointer rests before the notch peeks"
                        Segmented {
                            current: String(Settings.peekDelay)
                            model: [{ key: "0", label: "At once" }, { key: "90", label: "Quick" }, { key: "300", label: "Relaxed" }]
                            onPicked: k => Settings.peekDelay = Number(k)
                        }
                    }
                    SRow {
                        title: "Peek closes after"
                        hint: "How long the hover peek stays once the pointer leaves"
                        Segmented {
                            current: String(Settings.closeDelay)
                            model: [{ key: "200", label: "Short" }, { key: "380", label: "Normal" }, { key: "900", label: "Long" }]
                            onPicked: k => Settings.closeDelay = Number(k)
                        }
                    }
                    SRow {
                        title: "Border"
                        hint: "A thin outline around the notch and the pills"
                        Toggle {
                            checked: Settings.islandBorder
                            onToggled: Settings.islandBorder = !Settings.islandBorder
                        }
                    }
                    SRow { soon: true; title: "Style"; hint: "Attached to the top edge, or floating below it" }
                }
                Group {
                    title: "Pills"
                    SRow {
                        title: "Pills at once"
                        hint: "The most important ones win a place"
                        Segmented {
                            current: String(Settings.maxPills)
                            model: [1, 2, 3].map(n => ({ key: String(n), label: String(n) }))
                            segmentWidth: 44
                            onPicked: k => Settings.maxPills = Number(k)
                        }
                    }
                    SRow { soon: true; title: "Volume and brightness pop-ups"; hint: "A pill that shows the level as it changes" }
                }
                Group {
                    title: "Priority"
                    // when there are more pills than places, the more important ones show
                    // (PillPriority weighs what each is doing; these nudge it)
                    Repeater {
                        model: [
                            { key: "pillPrioMedia", title: "Media", hint: "Music and videos playing" },
                            { key: "pillPrioTimer", title: "Timer", hint: "The countdown and the stopwatch" },
                            { key: "pillPrioAgent", title: "Agent", hint: "Claude at work (a request for you always wins)" }
                        ]
                        delegate: SRow {
                            required property var modelData
                            title: modelData.title
                            hint: modelData.hint
                            Segmented {
                                current: String(Settings[modelData.key])
                                model: [{ key: "-1", label: "Low" }, { key: "0", label: "Normal" }, { key: "1", label: "High" }]
                                onPicked: k => Settings[modelData.key] = Number(k)
                            }
                        }
                    }
                }
            }

            // ---------------- workspaces ----------------
            Page {
                key: "workspaces"
                title: "Workspaces"
                subtitle: "Names that show where you are"
                Group {
                    title: "On screen"
                    SRow {
                        title: "Name on switch"
                        hint: "A cookie with the name rolls by when you switch to a named one"
                        Toggle {
                            checked: Settings.workspaceSwitchCookie
                            onToggled: Settings.workspaceSwitchCookie = !Settings.workspaceSwitchCookie
                        }
                    }
                }
                Group {
                    title: "Names"
                    // with more than one monitor, each has its own names: pick whose
                    SRow {
                        visible: root.monitors.length > 1
                        height: visible ? 54 : 0
                        title: "Monitor"
                        hint: "Each monitor names its own workspaces"
                        Segmented {
                            current: root.wsOutput
                            model: root.monitors.map(m => ({ key: m, label: m }))
                            onPicked: k => root.wsOutput = k
                        }
                    }
                    Repeater {
                        // the positions in use on that monitor, at least five
                        model: Math.max(5, Settings.workspaceNamesOn(root.wsOutput).length,
                            ...Niri.workspacesOn(root.wsOutput).map(w => w.idx))
                        delegate: SRow {
                            required property int index
                            title: "Workspace " + (index + 1)
                            hint: index === 0 ? (root.monitors.length > 1 ? "By position, on " + root.wsOutput : "By position") : ""
                            Field {
                                width: 200
                                text: Settings.workspaceNamesOn(root.wsOutput)[index] ?? ""
                                placeholder: "No name"
                                onCommitted: t => Settings.setWorkspaceName(root.wsOutput, index + 1, t)
                            }
                        }
                    }
                }
            }

            // ---------------- motion ----------------
            Page {
                key: "motion"
                title: "Motion"
                subtitle: "How things move"
                Group {
                    title: "Animations"
                    SRow {
                        title: "Speed"
                        hint: "Every animation, from the notch to the panels"
                        Segmented {
                            enabled: !Settings.reduceMotion
                            opacity: enabled ? 1 : 0.4
                            current: String(Settings.motionScale)
                            model: [{ key: "0.7", label: "Brisk" }, { key: "1", label: "Normal" }, { key: "1.4", label: "Calm" }]
                            onPicked: k => Settings.motionScale = Number(k)
                        }
                    }
                    SRow {
                        title: "Reduce motion"
                        hint: "Changes happen at once, without animating"
                        Toggle {
                            checked: Settings.reduceMotion
                            onToggled: Settings.reduceMotion = !Settings.reduceMotion
                        }
                    }
                }
            }

            // ---------------- notifications ----------------
            Page {
                key: "notifications"
                title: "Notifications"
                subtitle: Notifs.list.length ? Notifs.list.length + " kept" : "All clear"
                Group {
                    title: "Pop-ups"
                    SRow {
                        title: "Show a new one for"
                        hint: "Hovering a card keeps it; critical ones stay"
                        Segmented {
                            current: String(Settings.toastSeconds)
                            model: [3, 5, 8, 12].map(n => ({ key: String(n), label: n + "s" }))
                            onPicked: k => Settings.toastSeconds = Number(k)
                        }
                    }
                    SRow {
                        title: "Keep them for"
                        hint: "Older ones are cleared from the panel"
                        Segmented {
                            current: String(Settings.notifKeepDays)
                            model: [{ key: "0", label: "Until dismissed" }, { key: "1", label: "1 day" }, { key: "7", label: "1 week" }]
                            onPicked: k => Settings.notifKeepDays = Number(k)
                        }
                    }
                    SRow {
                        title: "Kept notifications"
                        hint: "They stay, even across restarts, until dismissed"
                        PillButton {
                            label: "Clear all"
                            enabled: Notifs.list.length > 0
                            onClicked: Notifs.clearAll()
                        }
                    }
                }
                Group {
                    title: "Sounds"
                    SRow {
                        title: "Notifications"
                        hint: "Two soft taps"
                        Toggle {
                            checked: Settings.soundNotify
                            onToggled: Settings.soundNotify = !Settings.soundNotify
                        }
                    }
                    SRow {
                        title: "Timer"
                        hint: "Two low notes when it ends"
                        Toggle {
                            checked: Settings.soundTimer
                            onToggled: Settings.soundTimer = !Settings.soundTimer
                        }
                    }
                    SRow {
                        title: "Reminders"
                        hint: "A soft rising chord when one is due"
                        Toggle {
                            checked: Settings.soundReminder
                            onToggled: Settings.soundReminder = !Settings.soundReminder
                        }
                    }
                }
                Group {
                    title: "Focus mode"
                    SRow {
                        title: "Focus mode"
                        hint: ShellState.focus ? "On" : "Off"
                        Toggle {
                            checked: ShellState.focus
                            onToggled: ShellState.focus = !ShellState.focus
                        }
                    }
                    SRow {
                        title: "Tuck the pills away"
                        hint: "Leaving a thin arc; hover it to bring one out"
                        Toggle {
                            checked: Settings.focusTucksPills
                            onToggled: Settings.focusTucksPills = !Settings.focusTucksPills
                        }
                    }
                    SRow {
                        title: "Hold notifications"
                        hint: "No pop-up and no sound; they wait in the panel"
                        Toggle {
                            checked: Settings.focusHoldsNotifications
                            onToggled: Settings.focusHoldsNotifications = !Settings.focusHoldsNotifications
                        }
                    }
                    SRow {
                        title: "Critical ones break through"
                        hint: "Urgent alerts still pop up and chime"
                        Toggle {
                            checked: Settings.criticalBreaksFocus
                            onToggled: Settings.criticalBreaksFocus = !Settings.criticalBreaksFocus
                        }
                    }
                    SRow { soon: true; title: "On a schedule"; hint: "Focus mode by itself at night, or during work hours" }
                }
                Group {
                    title: "Rules"
                    SRow { soon: true; title: "Per app"; hint: "Mute an app, or keep it out of the pop-ups" }
                    SRow { soon: true; title: "Group by app"; hint: "Stack an app's notifications in the panel" }
                }
            }

            // ---------------- media ----------------
            Page {
                key: "media"
                title: "Media"
                subtitle: Media.present ? "Playing from " + (Media.player?.identity ?? "a player") : "Nothing playing"
                Group {
                    title: "The media pill"
                    SRow {
                        title: "Stay while paused"
                        hint: "Off: it tucks in as soon as the music stops"
                        Toggle {
                            checked: Settings.mediaKeepPaused
                            onToggled: Settings.mediaKeepPaused = !Settings.mediaKeepPaused
                        }
                    }
                    SRow { soon: true; title: "Preferred player"; hint: "Which one the pill follows when several play" }
                }
                // ---- Spotify: the user's own Spotify app, then one sign-in ----
                Group {
                    title: "Spotify"
                    // signed in: who, and the plan (Premium found out on its own)
                    SRow {
                        visible: Spotify.connected
                        title: Spotify.profile?.name ?? ""
                        hint: !Spotify.profile?.product ? "Checking the plan…"
                            : Spotify.premium ? "Premium account · playlists and the queue can play from Pulsar"
                            : "Free account · Spotify lets only Premium start music from other apps"
                        PillButton {
                            label: "Sign out"
                            onClicked: Spotify.signOut()
                        }
                    }
                    // not signed in: the steps, for a first time
                    SRow {
                        visible: !Spotify.connected
                        title: "1 · Make your Spotify app"
                        hint: "Create app on Spotify's dashboard (free); pick Web API"
                        PillButton {
                            label: "Open dashboard"
                            onClicked: Spotify.openDashboard()
                        }
                    }
                    SRow {
                        visible: !Spotify.connected
                        title: "2 · Its Redirect URI"
                        hint: Spotify.redirectUri
                        PillButton {
                            label: "Copy"
                            onClicked: Spotify.copyRedirect()
                        }
                    }
                    SRow {
                        visible: !Spotify.connected
                        title: "3 · Its Client ID"
                        hint: "On the app's page, at the top"
                        Field {
                            width: 230
                            text: Settings.spotifyClientId
                            placeholder: "Paste it here"
                            onCommitted: t => Settings.spotifyClientId = t
                        }
                    }
                    SRow {
                        visible: !Spotify.connected
                        title: Spotify.signingIn ? "Waiting for your browser…" : "4 · Sign in"
                        hint: Spotify.error !== "" ? Spotify.error : Spotify.signingIn ? "Allow Pulsar on the Spotify page that opened" : "Your account, its picture and Premium are found on their own"
                        PillButton {
                            label: Spotify.signingIn ? "Cancel" : "Sign in"
                            onClicked: Spotify.signingIn ? Spotify.cancelSignIn() : Spotify.signIn()
                        }
                    }
                }
                Group {
                    title: "The media panel"
                    SRow { soon: true; title: "Lyrics"; hint: "Synced lyrics under the track" }
                    SRow { soon: true; title: "Colors from the album art"; hint: "The panel takes the cover's colors" }
                }
            }

            // ---------------- launcher ----------------
            Page {
                key: "launcher"
                title: "Launcher"
                subtitle: Launcher.hidden.length ? Launcher.hidden.length + " hidden" : "Finding and opening apps"
                Group {
                    title: "Search"
                    SRow {
                        title: "Most used first"
                        hint: "Apps you open often rise to the top"
                        Toggle {
                            checked: Settings.launcherLearns
                            onToggled: Settings.launcherLearns = !Settings.launcherLearns
                        }
                    }
                    SRow {
                        title: "Where apps come from"
                        hint: "A small logo for apps from Flatpak, Steam, AppImage, Snap…"
                        Toggle {
                            checked: Settings.launcherSources
                            onToggled: Settings.launcherSources = !Settings.launcherSources
                        }
                    }
                    SRow {
                        readonly property var nativeInfo: Launcher.sourceInfo[Launcher.nativeSource]
                        title: "Also for " + (nativeInfo ? nativeInfo.label : "the system's") + " apps"
                        hint: "The system's own package manager" + (Launcher.distro === "nixos" ? " (nixpkgs)" : "") + "; off, only the others show"
                        enabled: Settings.launcherSources
                        opacity: enabled ? 1 : 0.4
                        Toggle {
                            checked: Settings.launcherSourcesDefault
                            onToggled: Settings.launcherSourcesDefault = !Settings.launcherSourcesDefault
                        }
                    }
                }
                Group {
                    title: "Hidden apps"
                    // nothing hidden: a line on how to hide one
                    SRow {
                        visible: Launcher.hiddenApps.length === 0
                        title: "No hidden apps"
                        hint: "Right-click an app in the launcher and choose Hide"
                    }
                    // Show: the row folds away first (fades, slides aside, its height closes and
                    // the card shrinks with it), then the app is really unhidden
                    Repeater {
                        model: Launcher.hiddenApps
                        delegate: SRow {
                            id: hiddenRow
                            required property var modelData
                            property bool folding: false
                            height: folding ? 0 : 54
                            clip: true
                            opacity: folding ? 0 : 1
                            Behavior on height { NumberAnimation { duration: Motion.reduceMotion ? 0 : 260; easing.type: Easing.InOutCubic } }
                            Behavior on opacity { NumberAnimation { duration: Motion.reduceMotion ? 0 : 180 } }
                            transform: Translate { x: hiddenRow.folding ? 24 : 0; Behavior on x { NumberAnimation { duration: Motion.reduceMotion ? 0 : 220; easing.type: Easing.InCubic } } }
                            Timer {
                                id: unhideTimer
                                interval: Motion.reduceMotion ? 0 : 260
                                onTriggered: Launcher.unhide(hiddenRow.modelData.id)
                            }
                            title: Launcher.displayName(modelData)
                            hint: Launcher.aliases[modelData.id] ? modelData.name : (Launcher.badgeOf(modelData)?.label ?? modelData.genericName ?? modelData.id)
                            iconSource: Apps.iconSource(modelData.icon) || Quickshell.iconPath("application-x-executable", true)
                            badge: Launcher.badgeOf(modelData)
                            PillButton {
                                label: "Show"
                                onClicked: {
                                    if (hiddenRow.folding)
                                        return;
                                    hiddenRow.folding = true;
                                    unhideTimer.start();
                                }
                            }
                        }
                    }
                }
                Group {
                    title: "More than apps"
                    SRow {
                        title: "Calculator"
                        hint: "Type a sum, get the answer; Enter copies it"
                        Toggle {
                            checked: Settings.launcherCalculator
                            onToggled: Settings.launcherCalculator = !Settings.launcherCalculator
                        }
                    }
                    SRow { soon: true; title: "Web search"; hint: "Search the web when no app matches" }
                    SRow { soon: true; title: "Clipboard history"; hint: "What you copied, to paste again" }
                    SRow { soon: true; title: "Emoji"; hint: "Pick one by name" }
                }
            }

            // ---------------- wallpaper ----------------
            Page {
                key: "wallpaper"
                title: "Wallpaper"
                subtitle: Wallpapers.current.split("/").pop() || "None chosen yet"
                ClippingRectangle {
                    width: parent.width
                    height: width * 9 / 16 * 0.62
                    radius: Appearance.corner(27)
                    color: Appearance.m3.surfaceContainer
                    // a fine border, as Geist draws its cards
                    border.width: Appearance.geist ? 1 : 0
                    border.color: Appearance.m3.outlineVariant
                    Image {
                        anchors.fill: parent
                        source: Wallpapers.toUrl(Wallpapers.currentStill)
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 600
                        asynchronous: true
                    }
                }
                Group {
                    title: "Pictures"
                    SRow {
                        title: "Folder"
                        hint: "Where the picker looks for pictures"
                        Field {
                            width: 220
                            text: Wallpapers.directory.replace(Quickshell.env("HOME"), "~")
                            placeholder: "~/Pictures"
                            onCommitted: t => { if (t) Wallpapers.setDirectory(t); }
                        }
                    }
                    SRow {
                        title: "Crossfade"
                        hint: "A new wallpaper fades in over the old one"
                        Toggle {
                            checked: Settings.wallpaperFade
                            onToggled: Settings.wallpaperFade = !Settings.wallpaperFade
                        }
                    }
                    SRow {
                        title: "Video wallpapers"
                        hint: "MP4, WebM, MKV and MOV files play, muted (they use more power)"
                        Toggle {
                            checked: Settings.videoWallpapers
                            onToggled: Settings.videoWallpapers = !Settings.videoWallpapers
                        }
                    }
                    SRow { soon: true; title: "Slideshow"; hint: "A new one from the folder every so often" }
                    SRow { soon: true; title: "One per display"; hint: "A different wallpaper on each monitor" }
                    SRow {
                        title: "Pick a wallpaper"
                        hint: "Opens the picker in the notch"
                        PillButton {
                            label: "Choose…"
                            onClicked: ShellState.open(root.output, "wallpaper")
                        }
                    }
                }
            }

            // ---------------- agents ----------------
            Page {
                key: "agents"
                title: "Agents"
                subtitle: "Claude Code"
                Group {
                    title: "Claude"
                    SRow {
                        title: "Account"
                        hint: !Agents.installed ? "Claude Code isn't installed"
                            : !Agents.signedIn ? "Not signed in"
                            : Agents.connected ? "Signed in · connected to Pulsar"
                            : Agents.hooksWanted ? "Signed in · connecting…" : "Signed in · disconnected"
                        PillButton {
                            visible: !Agents.signedIn
                            label: Agents.installed ? "Sign in" : "Open terminal"
                            onClicked: Agents.installed ? Agents.signIn() : Agents.openTerminal()
                        }
                        Toggle {
                            visible: Agents.signedIn
                            checked: Agents.hooksWanted
                            onToggled: Agents.hooksWanted ? Agents.disconnect() : Agents.connect()
                        }
                    }
                    SRow {
                        title: "Answer permissions here"
                        hint: "Claude's permission requests open in the notch"
                        Toggle {
                            checked: Settings.agentApprovals
                            onToggled: Settings.agentApprovals = !Settings.agentApprovals
                        }
                    }
                    SRow {
                        title: "Plan usage from your login"
                        hint: "Reads your Claude login only to ask for your usage"
                        Toggle {
                            checked: Agents.usageAllowed
                            onToggled: Agents.usageAllowed ? Agents.declineUsage() : Agents.allowUsage()
                        }
                    }
                    SRow {
                        title: "Finished message"
                        hint: "How long the pill shows Claude's last line"
                        Segmented {
                            current: String(Settings.agentDoneSeconds)
                            model: [4, 8, 15].map(n => ({ key: String(n), label: n + "s" }))
                            onPicked: k => Settings.agentDoneSeconds = Number(k)
                        }
                    }
                }
                Group {
                    title: "More agents"
                    SRow { soon: true; title: "Codex, Gemini CLI and others"; hint: "Their work and limits beside Claude's" }
                    SRow { soon: true; title: "A sound when work ends"; hint: "A soft chime as the pill shows the result" }
                }
                StyledText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Connecting adds Pulsar's hooks and a status line to ~/.claude/settings.json; disconnecting takes out only those. Your own status line is never replaced."
                    font.pixelSize: Appearance.font.small
                    color: Appearance.m3.outline
                }
            }

            // ---------------- display (soon) ----------------
            Page {
                key: "display"
                title: "Display"
                subtitle: "Coming in a later version"
                Group {
                    title: "Screens"
                    SRow { soon: true; title: "Night light"; hint: "Warmer colors in the evening" }
                    SRow { soon: true; title: "Brightness"; hint: "A slider here; for now, pulsar call brightness" }
                    SRow { soon: true; title: "Scale and arrangement"; hint: "Each monitor's size and place" }
                }
                Group {
                    title: "Where things appear"
                    SRow { soon: true; title: "Pop-ups and requests"; hint: "The focused display, or always the same one" }
                    SRow { soon: true; title: "The island"; hint: "On every display, or on one" }
                }
            }

            // ---------------- power & idle (soon) ----------------
            Page {
                key: "power"
                title: "Power & idle"
                subtitle: "Coming in a later version"
                Group {
                    title: "When you step away"
                    SRow { soon: true; title: "Dim the screen after"; hint: "A gentle first step" }
                    SRow { soon: true; title: "Lock after"; hint: "With Pulsar's own lock screen" }
                    SRow { soon: true; title: "Suspend after"; hint: "On battery and on the wire" }
                    SRow { soon: true; title: "Keep awake"; hint: "While something plays, or until you say so" }
                }
                Group {
                    title: "Battery"
                    SRow { soon: true; title: "Low battery warning"; hint: "For the laptop and your devices" }
                    SRow { soon: true; title: "Charger sounds"; hint: "When you plug in or out" }
                }
            }

            // ---------------- shortcuts (soon) ----------------
            Page {
                key: "shortcuts"
                title: "Shortcuts"
                subtitle: "Coming in a later version"
                Group {
                    title: "Keys"
                    SRow { soon: true; title: "Launcher"; hint: "Set the key here, written into niri's config" }
                    SRow { soon: true; title: "Control center"; hint: "Any pulsar command can get a key" }
                    SRow { soon: true; title: "Focus mode" }
                }
                StyledText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Until then, bind keys in niri's config to pulsar commands, e.g. Mod+Space { spawn \"pulsar\" \"call\" \"launcher\"; } (pulsar help lists them)."
                    font.pixelSize: Appearance.font.small
                    color: Appearance.m3.outline
                }
            }

            // ---------------- about ----------------
            Page {
                key: "about"
                title: "Pulsar"
                subtitle: "Version " + Version.version + " · Quickshell on niri"
                Group {
                    title: "Version"
                    SRow {
                        title: "Pulsar " + Version.version
                        hint: Version.checkout
                            ? "Running from the checkout" + (Version.edited ? ", with local changes" : "")
                            : Version.date !== "" ? "Updated " + Version.date : ""
                    }
                }
                Group {
                    title: "Where things are"
                    SRow {
                        title: "Shell"
                        hint: Quickshell.shellPath("").replace(Quickshell.env("HOME"), "~")
                    }
                    SRow {
                        title: "Saved state"
                        hint: Quickshell.statePath("").replace(Quickshell.env("HOME"), "~")
                    }
                    SRow {
                        title: "Command line"
                        hint: "pulsar call settings · pulsar help"
                    }
                }
                Group {
                    title: "Easter eggs"
                    SRow {
                        title: "Snowflakes"
                        hint: "Every cookie becomes the NixOS logo"
                        Toggle {
                            checked: Settings.nixosCookies
                            onToggled: Settings.nixosCookies = !Settings.nixosCookies
                        }
                    }
                }
                Group {
                    title: "Keeping Pulsar"
                    SRow { soon: true; title: "Updates"; hint: "See what's new and update from here" }
                    SRow { soon: true; title: "Export and import"; hint: "Your settings as a file, for another machine" }
                }
                Group {
                    title: "Reset"
                    SRow {
                        title: "Back to the defaults"
                        hint: "Every setting here; your data stays"
                        PillButton {
                            label: confirm ? "Sure?" : "Reset"
                            property bool confirm: false
                            danger: confirm
                            onClicked: {
                                if (confirm) {
                                    Settings.resetAll();
                                    confirm = false;
                                } else {
                                    confirm = true;
                                }
                            }
                            onContainsMouseChanged: if (!containsMouse) confirm = false
                        }
                    }
                }
            }
        }
    }

    // ================= building blocks =================

    // a page: its header, then its groups; only the chosen one shows
    component Page: Column {
        id: pg
        property string key
        property string title
        property string subtitle
        default property alias body: inner.data
        visible: root.page === key
        width: parent.width
        spacing: 14
        Column {
            spacing: 3
            StyledText {
                text: pg.title
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }
            Caps {
                visible: text !== ""
                text: pg.subtitle
            }
        }
        Column {
            id: inner
            width: parent.width
            spacing: 14
        }
    }

    // a titled card of rows
    component Group: Column {
        id: grp
        property string title
        default property alias rows: list.data
        width: parent.width
        spacing: 7
        Caps {
            x: 4
            text: grp.title
        }
        Rectangle {
            width: parent.width
            height: list.implicitHeight
            // concentric with every control: a row's control sits as far from the side as
            // from the row's top (computed), and 27 = a 34 px pill's 17 + its 10 px gap
            // = a toggle's 12 + its 15 px gap
            radius: Appearance.corner(27)
            color: Appearance.m3.surfaceContainer
            // a fine border, as Geist draws its cards
            border.width: Appearance.geist ? 1 : 0
            border.color: Appearance.m3.outlineVariant
            Column {
                id: list
                width: parent.width
            }
        }
    }

    // a setting: its name and a line of help, the control on the right
    component SRow: Item {
        id: sr
        property string title
        property string hint
        property bool soon: false // planned, not there yet: dimmed, with a "soon" tag
        property string iconSource: "" // an app icon before the title (the hidden apps)
        property var badge: null // a source mark before the control (the hidden apps; Launcher.badgeOf)
        default property alias control: slot.data
        width: parent.width
        height: 54
        IconImage {
            id: rowIcon
            visible: sr.iconSource !== ""
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 24
            source: sr.iconSource
            asynchronous: true
        }
        Column {
            anchors.left: parent.left
            anchors.leftMargin: rowIcon.visible ? 16 + 24 + 12 : 16
            anchors.right: slot.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            opacity: sr.soon ? 0.5 : 1
            StyledText {
                text: sr.title
                font.weight: Font.Medium
            }
            StyledText {
                visible: text !== ""
                width: parent.width
                elide: Text.ElideRight
                text: sr.hint
                font.pixelSize: Appearance.font.small
                color: Appearance.m3.outline
            }
        }
        Row {
            id: slot
            anchors.right: parent.right
            anchors.rightMargin: (sr.height - height) / 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            SourceBadge {
                info: Settings.launcherSources ? sr.badge : null
                anchors.verticalCenter: parent.verticalCenter
                size: 14
            }
            SoonTag {
                visible: sr.soon
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // a tonal pill button
    component PillButton: MouseArea {
        id: pb
        property string label
        property bool danger: false
        width: pbText.implicitWidth + 28
        height: 34
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        opacity: enabled ? 1 : 0.4
        Rectangle {
            anchors.fill: parent
            radius: Appearance.round(height)
            color: pb.danger ? Appearance.m3.errorContainer
                : pb.containsMouse ? Appearance.m3.surfaceContainerHighest : Appearance.m3.surfaceContainerHigh
            Behavior on color { ColorAnimation { duration: Motion.fade } }
        }
        StyledText {
            id: pbText
            anchors.centerIn: parent
            text: pb.label
            font.family: Appearance.font.mono
            font.pixelSize: Appearance.font.small
            color: pb.danger ? Appearance.m3.errorContainerFg : Appearance.m3.surfaceFg
        }
    }

    // a one-line text field in a pill; Enter (or leaving it) commits
    component Field: Rectangle {
        id: fld
        property string text
        property string placeholder
        signal committed(string text)
        height: 34
        radius: Appearance.round(height)
        color: Appearance.m3.surfaceContainerHigh
        border.width: input.activeFocus ? 1 : 0
        border.color: Appearance.m3.outline
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            verticalAlignment: TextInput.AlignVCenter
            text: fld.text
            clip: true
            color: Appearance.m3.surfaceFg
            selectionColor: Appearance.m3.primary
            selectedTextColor: Appearance.m3.primaryFg
            font.family: Appearance.font.mono
            font.pixelSize: Appearance.font.small
            onAccepted: {
                fld.committed(text.trim());
                focus = false;
            }
            onActiveFocusChanged: if (!activeFocus && text.trim() !== fld.text) fld.committed(text.trim())
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                text: fld.placeholder
                font: input.font
                color: Appearance.m3.outline
            }
        }
    }
}
