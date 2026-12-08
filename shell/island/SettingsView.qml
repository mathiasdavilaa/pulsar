import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The settings app (after Umbra's, in its own floating window: island/SettingsWindow.qml),
// with the technical-drawing touches of references/design/: a faint dot grid behind
// everything with crosshair marks in its corners, small mono captions ("01 / LOOK & FEEL")
// over big titles, hairline borders and plenty of room.
//  - left, a card: who you are (your Spotify picture, else your initial), the pages in
//    sections, the one open on a light pill; "saved as you go" at its foot
//  - top: a search that narrows the page's rows, and ×
//  - the page: a caption, the title, a line under it; on the pages that change how
//    things look, a live preview: your wallpaper with a little notch on it, under the
//    dot grid, with corner marks and the monitor's name and size
//  - groups: a mono caption over a card of rows, hairline rules between them
// Every change applies at once and is saved (config/Settings.qml → settings.json).
Item {
    id: root

    required property string output
    signal closeRequested

    property string page: "general"
    property string query: "" // the search: rows whose title or help match it
    readonly property int sideW: 236
    readonly property int gap: 14

    readonly property var pages: [
        { key: "general", label: "General", code: 0xF062E, section: "Look & feel" },        // tune
        { key: "island", label: "Island", code: 0xF10A9, section: "Look & feel" },          // dock-top
        { key: "motion", label: "Motion", code: 0xF046E, section: "Look & feel" },          // run-fast
        { key: "wallpaper", label: "Wallpaper", code: 0xF02E9, section: "Look & feel" },    // image
        { key: "workspaces", label: "Workspaces", code: 0xF0570, section: "Shell" },        // view-grid
        { key: "notifications", label: "Notifications", code: 0xF009A, section: "Shell" },
        { key: "media", label: "Media", code: 0xF075A, section: "Shell" },                  // music
        { key: "launcher", label: "Launcher", code: 0xF003B, section: "Shell" },            // apps
        { key: "agents", label: "Agents", code: 0xF0674, section: "Shell" },                // sparkles
        // pages with nothing working yet: listed as "soon"
        { key: "display", label: "Display", code: 0xF0379, section: "System", soon: true }, // monitor
        { key: "power", label: "Power & idle", code: 0xF0425, section: "System", soon: true },
        { key: "shortcuts", label: "Shortcuts", code: 0xF030C, section: "System", soon: true }, // keyboard
        { key: "about", label: "About", code: 0xF02FC, section: "" }                        // information
    ]
    readonly property var current: pages.find(p => p.key === page) ?? pages[0]
    readonly property int currentIndex: pages.indexOf(current)

    implicitWidth: 1120
    implicitHeight: 740

    focus: true
    Keys.onEscapePressed: {
        if (root.query !== "")
            root.query = "";
        else
            root.closeRequested();
    }

    onPageChanged: {
        flick.contentY = 0;
        query = "";
        // signed in elsewhere meanwhile (another copy, a terminal): find out
        if (page === "media" && !Spotify.connected && !Spotify.signingIn)
            Spotify.refreshProfile();
    }
    onVisibleChanged: if (!visible) {
        page = "general";
        wsOutput = output;
    }

    // a page asked for from outside (the launcher's "/settings" rows)
    Connections {
        target: ShellState
        function onSettingsPageChanged() {
            if (ShellState.settingsPage !== "")
                root.page = ShellState.settingsPage;
        }
    }

    // the Workspaces page: the connected monitors, and whose names it shows (the one
    // the settings opened on, at first)
    readonly property var monitors: Quickshell.screens.map(s => s.name)
    property string wsOutput: output

    // ================= the ground: a faint dot grid, crosshairs in the corners =================
    DotGrid {
        anchors.fill: parent
    }
    CornerMarks {
        anchors.fill: parent
        anchors.margins: 6
    }

    // ================= left: who, and the pages =================
    Rectangle {
        id: side
        x: 16
        y: 16
        width: root.sideW
        height: parent.height - 32
        radius: Appearance.corner(20)
        color: Appearance.m3.surfaceContainer
        border.width: 1
        border.color: Appearance.m3.outlineVariant

        // you: your Spotify picture (else your initial), your name, the version
        Item {
            id: you
            x: 12
            y: 12
            width: parent.width - 24
            height: 52
            Rectangle {
                id: avatar
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                height: 36
                radius: 18
                color: Appearance.m3.surfaceContainerHighest
                clip: true
                StyledText {
                    anchors.centerIn: parent
                    visible: !face.visible
                    text: root.userName.charAt(0).toUpperCase()
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                ClippingRectangle {
                    id: face
                    anchors.fill: parent
                    radius: 18
                    visible: (Spotify.profile?.image ?? "") !== ""
                    color: "transparent"
                    Image {
                        anchors.fill: parent
                        source: Spotify.profile?.image ?? ""
                        sourceSize: Qt.size(72, 72)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
            }
            Column {
                anchors.left: avatar.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                StyledText {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.userName
                    font.weight: Font.DemiBold
                }
                StyledText {
                    text: "Pulsar " + Version.version
                    font.family: Appearance.font.mono
                    font.pixelSize: 11
                    color: Appearance.m3.outline
                }
            }
        }
        Rectangle {
            id: youRule
            anchors.top: you.bottom
            anchors.topMargin: 10
            x: 12
            width: parent.width - 24
            height: 1
            color: Appearance.m3.outlineVariant
        }

        Flickable {
            anchors.top: youRule.bottom
            anchors.topMargin: 8
            anchors.bottom: foot.top
            anchors.bottomMargin: 8
            x: 8
            width: parent.width - 16
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: list
                width: parent.width
                spacing: 2
                Repeater {
                    model: root.pages
                    delegate: Column {
                        id: entryBox
                        required property var modelData
                        required property int index
                        readonly property bool opensSection: modelData.section !== "" && (index === 0 || root.pages[index - 1].section !== modelData.section)
                        width: list.width
                        spacing: 2
                        // a section's caption, before its first page (a rule before About)
                        Item {
                            visible: entryBox.opensSection || (entryBox.modelData.section === "" && entryBox.index > 0)
                            width: parent.width
                            height: entryBox.opensSection ? 30 : 13
                            Caps {
                                visible: entryBox.opensSection
                                x: 10
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 6
                                text: entryBox.modelData.section
                            }
                            Rectangle {
                                visible: !entryBox.opensSection
                                anchors.verticalCenter: parent.verticalCenter
                                x: 4
                                width: parent.width - 8
                                height: 1
                                color: Appearance.m3.outlineVariant
                            }
                        }
                        MouseArea {
                            id: entry
                            readonly property bool selected: root.page === entryBox.modelData.key
                            width: parent.width
                            height: 34
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.page = entryBox.modelData.key
                            Rectangle {
                                anchors.fill: parent
                                radius: Appearance.round(height)
                                color: entry.selected ? Appearance.m3.primary
                                    : entry.containsMouse ? Appearance.m3.surfaceContainerHigh : "transparent"
                                Behavior on color { ColorAnimation { duration: Motion.fade } }
                            }
                            Icon {
                                id: entryIcon
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                code: entryBox.modelData.code
                                font.pixelSize: 15
                                color: entry.selected ? Appearance.m3.primaryFg : Appearance.m3.surfaceVariantFg
                            }
                            StyledText {
                                anchors.left: entryIcon.right
                                anchors.leftMargin: 11
                                anchors.verticalCenter: parent.verticalCenter
                                text: entryBox.modelData.label
                                font.weight: entry.selected ? Font.Medium : Font.Normal
                                color: entry.selected ? Appearance.m3.primaryFg : Appearance.m3.surfaceFg
                            }
                            SoonTag {
                                visible: entryBox.modelData.soon ?? false
                                anchors.right: parent.right
                                anchors.rightMargin: (parent.height - height) / 2
                                anchors.verticalCenter: parent.verticalCenter
                                lit: entry.selected
                            }
                        }
                    }
                }
            }
        }

        // the foot: nothing to save by hand
        Row {
            id: foot
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            x: 16
            spacing: 7
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                radius: 3
                color: Appearance.m3.primary
            }
            Caps {
                anchors.verticalCenter: parent.verticalCenter
                text: "Saved as you go"
            }
        }
    }

    // your name: the Spotify one when signed in, else the system's
    readonly property string userName: Spotify.profile?.name || Quickshell.env("USER") || "You"

    // ================= top: search the page, close =================
    Item {
        id: topBar
        anchors.left: side.right
        anchors.leftMargin: 20
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: 16
        height: 38

        Rectangle {
            width: Math.min(360, parent.width - 60)
            height: parent.height
            radius: Appearance.round(height)
            color: Appearance.m3.surfaceContainer
            border.width: 1
            border.color: search.activeFocus ? Appearance.m3.outline : Appearance.m3.outlineVariant
            Icon {
                id: searchIcon
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF0349 // magnify
                font.pixelSize: 14
                color: Appearance.m3.outline
            }
            TextInput {
                id: search
                anchors.left: searchIcon.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: root.query
                onTextEdited: root.query = text
                color: Appearance.m3.surfaceFg
                selectionColor: Appearance.m3.primary
                selectedTextColor: Appearance.m3.primaryFg
                font.family: Appearance.font.family
                font.pixelSize: 13
                clip: true
                Keys.onEscapePressed: event => {
                    if (root.query !== "") {
                        root.query = "";
                        event.accepted = true;
                    } else {
                        event.accepted = false;
                    }
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    text: "Search this page…"
                    color: Appearance.m3.outline
                    font: search.font
                }
            }
        }
        CircleButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            size: 34
            code: 0xF0156 // close
            onClicked: root.closeRequested()
        }
    }

    // ================= the page =================
    Flickable {
        id: flick
        anchors.left: side.right
        anchors.leftMargin: 20
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.top: topBar.bottom
        anchors.topMargin: 18
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        contentHeight: pageCol.implicitHeight + 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: pageCol
            width: flick.width
            spacing: 18

            // ---------------- general ----------------
            Page {
                key: "general"
                preview: true
                title: "General"
                subtitle: "How Pulsar looks and behaves"
                Group {
                    title: "Look"
                    // the design style: Pulsar's own shapes, or a trial of Vercel's Geist
                    ChoiceRow {
                        title: "Design style"
                        hint: "The shapes and the palette of the whole shell"
                        current: Appearance.geist ? "geist" : "pulsar" // (a style since removed reads as Pulsar)
                        options: [
                            { key: "pulsar", label: "Pulsar", hint: "Pills, cookies and round cards", shape: "pill" },
                            { key: "geist", label: "Geist", hint: "Vercel's grays, small corners, racing details", shape: "square" }
                        ]
                        onPicked: k => Settings.designStyle = k
                    }
                    ChoiceRow {
                        enabled: !Appearance.geist
                        opacity: enabled ? 1 : 0.4
                        title: "Colors"
                        hint: Appearance.geist ? "Geist brings its own palette" : "The shell's palette (and your apps', with \"Color the desktop too\")"
                        current: Appearance.theme
                        options: [
                            { key: "tracing", label: "Tracing", hint: "Black ground, monochrome, hues only for meaning",
                                swatches: ["#000000", "#171717", "#2e2e2e", "#ababab", "#e8e8e8"] },
                            { key: "matugen", label: "Matugen", hint: "A palette from your wallpaper",
                                swatches: Appearance.wallpaperPalette
                                    ? [Appearance.wallpaperPalette.surfaceContainer, Appearance.wallpaperPalette.primaryContainer, Appearance.wallpaperPalette.primary, Appearance.wallpaperPalette.secondary, Appearance.wallpaperPalette.tertiary]
                                    : ["#1d1b20", "#4f378b", "#d0bcff", "#ccc2dc", "#efb8c8"] }
                        ]
                        onPicked: k => Appearance.theme = k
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
                    ChoiceRow {
                        title: "Time format"
                        hint: "In the notch, the control center and the lock screen"
                        current: Settings.clock24h ? "24" : "12"
                        options: [
                            { key: "24", label: "24-hour", hint: "Through the day", sample: Appearance.locale.toString(new Date(), "HH:mm") },
                            { key: "12", label: "12-hour", hint: "With AM and PM", sample: Appearance.locale.toString(new Date(), "h:mm AP") }
                        ]
                        onPicked: k => Settings.clock24h = k === "24"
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
                preview: true
                title: "Island"
                subtitle: "The notch and the pills beside it"
                Group {
                    title: "Monitors"
                    // one switch per connected monitor; at least one stays on, and all on
                    // is stored as [] (every monitor, the ones plugged in later too)
                    Repeater {
                        model: root.monitors
                        SRow {
                            id: monRow
                            required property string modelData
                            required property int index
                            readonly property bool on: ShellState.hosts(modelData)
                            title: modelData
                            hint: index > 0 ? "" : ShellState.outputs.length === 1 && root.monitors.length > 1
                                ? "Everything opens here, wherever the focus is"
                                : "The island shows on each monitor that's on"
                            Toggle {
                                checked: monRow.on
                                enabled: !monRow.on || ShellState.outputs.length > 1
                                onToggled: {
                                    const name = monRow.modelData;
                                    const cur = ShellState.outputs.slice();
                                    const next = monRow.on ? cur.filter(n => n !== name) : cur.concat([name]);
                                    Settings.shellMonitors = root.monitors.every(m => next.includes(m)) ? [] : next;
                                }
                            }
                        }
                    }
                }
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
                preview: true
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
                        title: "Transition"
                        hint: !Settings.wallpaperFade ? "A new wallpaper just appears"
                            : Settings.wallpaperTransition === "fade" ? "A new wallpaper fades in over the old one"
                            : "A new wallpaper sweeps in from the left, on a wave"
                        Segmented {
                            current: !Settings.wallpaperFade ? "none" : Settings.wallpaperTransition
                            model: [{ key: "wave", label: "Wave" }, { key: "fade", label: "Fade" }, { key: "none", label: "None" }]
                            onPicked: k => {
                                Settings.wallpaperFade = k !== "none";
                                if (k !== "none")
                                    Settings.wallpaperTransition = k;
                            }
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

    // a page: a caption ("02 / ISLAND"), the title and its line, a live preview on the
    // pages that change how things look, then its groups; only the chosen one shows
    component Page: Column {
        id: pg
        property string key
        property string title
        property string subtitle
        property bool preview: false
        default property alias body: inner.data
        visible: root.page === key
        width: parent.width
        spacing: 18
        Column {
            spacing: 6
            StyledText {
                text: String(root.currentIndex + 1).padStart(2, "0") + " / " + (root.current.section || "Pulsar").toUpperCase() + " / " + pg.title.toUpperCase()
                font.family: Appearance.font.mono
                font.pixelSize: 10
                font.letterSpacing: 1.2
                color: Appearance.m3.outline
            }
            StyledText {
                text: pg.title
                font.pixelSize: 30
                font.weight: Font.DemiBold
                font.letterSpacing: -0.6
            }
            StyledText {
                visible: text !== ""
                text: pg.subtitle
                color: Appearance.m3.surfaceVariantFg
            }
        }
        PreviewBanner {
            visible: pg.preview
            width: parent.width
        }
        Column {
            id: inner
            width: parent.width
            spacing: 18
        }
    }

    // a titled card of rows: a mono caption, the rows with hairline rules between them
    component Group: Column {
        id: grp
        property string title
        default property alias rows: list.data
        width: parent.width
        spacing: 8
        StyledText {
            x: 2
            text: "— " + grp.title.toUpperCase()
            font.family: Appearance.font.mono
            font.pixelSize: 10
            font.letterSpacing: 1.2
            color: Appearance.m3.outline
        }
        Rectangle {
            width: parent.width
            height: list.implicitHeight
            radius: Appearance.corner(20)
            color: Appearance.m3.surfaceContainer
            border.width: 1
            border.color: Appearance.m3.outlineVariant
            clip: true
            Column {
                id: list
                width: parent.width
            }
        }
    }

    // a setting: its name and a line of help, the control on the right; folds away
    // while the search doesn't match it
    component SRow: Item {
        id: sr
        property string title
        property string hint
        property bool soon: false // planned, not there yet: dimmed, with a "soon" tag
        property string iconSource: "" // an app icon before the title (the hidden apps)
        property var badge: null // a source mark before the control (the hidden apps; Launcher.badgeOf)
        default property alias control: slot.data
        readonly property bool matches: root.query === "" || (title + " " + hint).toLowerCase().includes(root.query.toLowerCase())
        width: parent.width
        height: matches ? 60 : 0
        clip: true
        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        IconImage {
            id: rowIcon
            visible: sr.iconSource !== ""
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 24
            source: sr.iconSource
            asynchronous: true
        }
        Column {
            anchors.left: parent.left
            anchors.leftMargin: rowIcon.visible ? 18 + 24 + 12 : 18
            anchors.right: slot.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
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
            anchors.rightMargin: (60 - height) / 2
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
        // a hairline under each row (the card's own edge hides the last one's)
        Rectangle {
            anchors.bottom: parent.bottom
            x: 18
            width: parent.width - 36
            height: 1
            color: Appearance.m3.outlineVariant
            opacity: 0.6
        }
    }

    // a choice shown as big cards (after Umbra's): the title and help above, a card per
    // option with its name, a line, and a sample of it (a shape, colours or some text);
    // the chosen one outlined and ticked. Options: [{ key, label, hint, sample?,
    // swatches?: [colours], shape?: "pill" | "square" }]
    component ChoiceRow: Item {
        id: cr
        property string title
        property string hint
        property var options: []
        property string current
        signal picked(string key)
        readonly property bool matches: root.query === "" || (title + " " + hint).toLowerCase().includes(root.query.toLowerCase())
        width: parent.width
        height: matches ? head.implicitHeight + 16 + 96 + 18 + 12 : 0
        clip: true
        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Column {
            id: head
            x: 18
            y: 14
            width: parent.width - 36
            spacing: 3
            StyledText {
                text: cr.title
                font.weight: Font.Medium
            }
            StyledText {
                visible: text !== ""
                width: parent.width
                elide: Text.ElideRight
                text: cr.hint
                font.pixelSize: Appearance.font.small
                color: Appearance.m3.outline
            }
        }
        Row {
            id: cards
            x: 18
            anchors.top: head.bottom
            anchors.topMargin: 14
            width: parent.width - 36
            spacing: 10
            Repeater {
                model: cr.options
                delegate: MouseArea {
                    id: card
                    required property var modelData
                    readonly property bool chosen: cr.current === modelData.key
                    width: (cards.width - cards.spacing * (cr.options.length - 1)) / cr.options.length
                    height: 96
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cr.picked(modelData.key)
                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.corner(14)
                        color: card.chosen ? Appearance.m3.surfaceContainerHighest
                            : card.containsMouse ? Appearance.m3.surfaceContainerHigh : Appearance.m3.surfaceContainerLow
                        border.width: card.chosen ? 1.5 : 1
                        border.color: card.chosen ? Appearance.m3.primary : Appearance.m3.outlineVariant
                        Behavior on color { ColorAnimation { duration: Motion.fade } }
                    }
                    // the sample, top left
                    Item {
                        x: 14
                        y: 14
                        width: parent.width - 28
                        height: 26
                        StyledText {
                            visible: (card.modelData.sample ?? "") !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: card.modelData.sample ?? ""
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                        }
                        Row {
                            visible: (card.modelData.swatches ?? []).length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5
                            Repeater {
                                model: card.modelData.swatches ?? []
                                Rectangle {
                                    required property var modelData
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: modelData
                                    border.width: 1
                                    border.color: Appearance.m3.outlineVariant
                                }
                            }
                        }
                        // a shape's sample: a little notch-and-control in that style
                        Row {
                            visible: (card.modelData.shape ?? "") !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Rectangle {
                                width: 46
                                height: 22
                                radius: card.modelData.shape === "square" ? 5 : 11
                                color: Appearance.m3.primary
                            }
                            Rectangle {
                                width: 22
                                height: 22
                                radius: card.modelData.shape === "square" ? 5 : 11
                                color: "transparent"
                                border.width: 1.5
                                border.color: Appearance.m3.outline
                            }
                        }
                    }
                    // the tick
                    Rectangle {
                        visible: card.chosen
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        y: 12
                        width: 20
                        height: 20
                        radius: 10
                        color: Appearance.m3.primary
                        Icon {
                            anchors.centerIn: parent
                            code: 0xF012C // check
                            font.pixelSize: 12
                            color: Appearance.m3.primaryFg
                        }
                    }
                    Column {
                        x: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        width: parent.width - 28
                        spacing: 1
                        StyledText {
                            text: card.modelData.label
                            font.weight: Font.Medium
                        }
                        StyledText {
                            visible: text !== ""
                            width: parent.width
                            elide: Text.ElideRight
                            text: card.modelData.hint ?? ""
                            font.pixelSize: Appearance.font.small
                            color: Appearance.m3.outline
                        }
                    }
                }
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            x: 18
            width: parent.width - 36
            height: 1
            color: Appearance.m3.outlineVariant
            opacity: 0.6
        }
    }

    // the live preview: your wallpaper with a little notch on it, under the dot grid,
    // crosshairs in its corners and the monitor written along its edge
    component PreviewBanner: ClippingRectangle {
        id: pv
        height: 168
        radius: Appearance.corner(20)
        color: Appearance.m3.surfaceContainer
        border.width: 1
        border.color: Appearance.m3.outlineVariant
        readonly property var screen: Quickshell.screens.find(s => s.name === root.output) ?? Quickshell.screens[0]
        Image {
            anchors.fill: parent
            source: Wallpapers.toUrl(Wallpapers.currentStill)
            sourceSize.width: 900
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: 0.85
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha("#000000", 0.25) }
                GradientStop { position: 1; color: Qt.alpha("#000000", 0.6) }
            }
        }
        DotGrid {
            anchors.fill: parent
            dotOpacity: 0.22
        }
        CornerMarks {
            anchors.fill: parent
            anchors.margins: 10
        }
        // the notch, as it looks now
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: -1
            width: 188
            height: 30
            radius: Appearance.island.compactRadius * 0.8
            color: Appearance.m3.surfaceContainerLowest
            border.width: Appearance.bar.border
            border.color: Appearance.color.border
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: index === 1 ? 9 : 4
                        height: width
                        radius: width / 2
                        color: index === 1 ? Appearance.m3.primary : Appearance.m3.outline
                    }
                }
            }
            StyledText {
                anchors.centerIn: parent
                text: Appearance.locale.toString(new Date(), Settings.timeFormat)
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }
        StyledText {
            x: 18
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            text: "PREVIEW · LIVE"
            font.family: Appearance.font.mono
            font.pixelSize: 10
            font.letterSpacing: 1.2
            color: Qt.alpha("#ffffff", 0.75)
        }
        StyledText {
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            text: (pv.screen?.name ?? "") + " / " + (pv.screen?.width ?? 0) + "×" + (pv.screen?.height ?? 0)
            font.family: Appearance.font.mono
            font.pixelSize: 10
            font.letterSpacing: 1.2
            color: Qt.alpha("#ffffff", 0.75)
        }
    }

    // a faint grid of dots (the moodboard's technical paper)
    component DotGrid: Canvas {
        id: dg
        property real step: 22
        property real dotOpacity: 0.1
        property color dotColor: Appearance.m3.surfaceFg
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onDotColorChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.fillStyle = Qt.alpha(dotColor, dotOpacity);
            for (let x = step / 2; x < width; x += step)
                for (let y = step / 2; y < height; y += step)
                    c.fillRect(Math.round(x), Math.round(y), 1.5, 1.5);
        }
    }

    // crosshairs in the four corners, as on a technical drawing
    component CornerMarks: Item {
        id: cm
        property real size: 10
        property color markColor: Qt.alpha(Appearance.m3.surfaceFg, 0.35)
        Repeater {
            model: 4
            Item {
                required property int index
                x: index % 2 === 0 ? 0 : cm.width - cm.size
                y: index < 2 ? 0 : cm.height - cm.size
                width: cm.size
                height: cm.size
                Rectangle { anchors.centerIn: parent; width: cm.size; height: 1; color: cm.markColor }
                Rectangle { anchors.centerIn: parent; width: 1; height: cm.size; color: cm.markColor }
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
