# Pulsar

A desktop shell for the [niri](https://github.com/YaLTeR/niri) Wayland compositor, built with [Quickshell](https://quickshell.org). Everything lives in one **island** at the top of the screen: a notch that grows into whatever you need (a control center, panels, a launcher, notifications, an agent's progress) and back. Small **pills** ride beside it for what's going on right now: music, a timer, a coding agent at work.

Pulsar is colored with the [Tracing](https://github.com/mathiasdavilaa/tracing-theme) theme (OLED black, monochrome, hues only for meaning) and drawn with Material 3 Expressive shapes: cookies, pills, tonal tiles.

> This is the first version of these docs. Pulsar is young and changes quickly.

## Contents

- [Requirements](#requirements)
- [Installing on NixOS](#installing-on-nixos)
- [Running it](#running-it)
- [A tour](#a-tour)
- [Your apps follow the colors](#your-apps-follow-the-colors)
- [Settings](#settings)
- [The `pulsar` command](#the-pulsar-command)
- [Keybindings](#keybindings)
- [Coding agents (Claude Code)](#coding-agents-claude-code)
- [Privacy and what is stored](#privacy-and-what-is-stored)
- [Troubleshooting](#troubleshooting)

## Requirements

- **niri** (built and tested on niri 26.04, NixOS)
- **Quickshell 0.3.2** (the `qs` command), Qt 6.12
- **Fonts**: Geist, Geist Mono and GeistMono Nerd Font (for the icons)
- Services Pulsar talks to: PipeWire, UPower, BlueZ, NetworkManager, MPRIS players, polkit
- Command-line tools it calls: `kitty` (terminal apps and Claude sign-in), `pw-play` (sounds), `notify-send` (the timer and reminders), `nmcli` (DNS), `ip`, `ping` and `curl` (the network panel), `perl` (small helper scripts)
- Optional: [Claude Code](https://claude.com/claude-code), for the agent features

Pulsar takes over a few desktop roles. Nothing else should be running for them:

- the **notification server** (no mako, dunst or swaync),
- the **polkit authentication agent** (no polkit-gnome or similar),
- the **wallpaper** (it draws its own; no swaybg or swww).

## Installing on NixOS

Pulsar is a flake. Add it to your system flake:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    pulsar = {
      url = "github:mathiasdavilaa/pulsar";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, pulsar, ... }: {
    nixosConfigurations.my-machine = nixpkgs.lib.nixosSystem {
      modules = [
        ./configuration.nix
        pulsar.nixosModules.default
        { programs.pulsar.enable = true; }
      ];
    };
  };
}
```

`programs.pulsar.enable` installs the `pulsar` command with everything it calls, the Geist fonts, and a user service that starts Pulsar with your niri session (`systemctl --user status pulsar`). Options:

| Option | Default | |
|---|---|---|
| `programs.pulsar.enable` | `false` | install and run Pulsar |
| `programs.pulsar.autostart` | `true` | start it with the graphical session; off to start it yourself (`spawn-at-startup "pulsar" "run"` in niri) |
| `programs.pulsar.ddc` | `true` | brightness for external monitors over DDC/CI: loads `i2c-dev` and ddcutil's udev rules (the logged-in user gets access; no group). Takes effect after a reboot, or `sudo modprobe i2c-dev` |
| `programs.pulsar.fonts` | `true` | install Geist, Geist Mono and GeistMono Nerd Font |
| `programs.pulsar.package` | this flake's | the package to use |

The flake also has `packages.<system>.default` (try it: `nix run github:mathiasdavilaa/pulsar -- run`) and `overlays.default`. Your settings and data are kept across updates.

## Running it

Installed with the NixOS module, it starts with your session. From a clone of this repository:

```sh
shell/bin/pulsar start
```

It reloads itself when its files change. To restart it: `pulsar restart` (also `pulsar start` and `pulsar stop`; see [the `pulsar` command](#the-pulsar-command)).

To start a clone with niri, add this to `~/.config/niri/config.kdl`:

```kdl
spawn-at-startup "/path/to/this/repo/shell/bin/pulsar" "run"
```

## A tour

### The island

The notch at the top of the screen has a few stages:

- **At rest** it shows your workspaces (the active one is a cookie) and the time. A small bell appears on the right while notifications wait unseen and, on a laptop, the battery's level after it (a bolt while charging, red when low).
  The cookie rolls toward the workspace you switch to. Up to 5 show at once; with more, the row slides along as you move, and a smaller dot at an edge means there are more that way. Right-click a workspace dot to send that workspace to the next monitor (a trial). Give workspaces names in Settings → Workspaces (each monitor its own, when there are several), and switching to a named one shows its name for a second on a big cookie that rolls in from the side you came from. It can be turned off there.
- **Hover** it to peek: workspaces and the focused app, the agents button, the date and time, the song playing, the notifications bell, network, Bluetooth and batteries.
- **Click** it to open the control center.

When something opens, the notch reshapes around it, and it stays until you press Esc or click outside it. Panels stack: open Settings from the control center, then the wallpaper picker from Settings, and Esc (or the back arrow) walks back the same way, one panel at a time. After Esc steps back, the notch closes a second later unless the pointer is on it; with nothing underneath, Esc closes it. A panel opened from the command line or a keybind (`pulsar call …`) takes the keyboard, so Esc works right away; one opened with the pointer gets it once you click it.

### The control center

- a **volume slider** (› opens the sound panel);
- tiles for **network**, **Bluetooth** and **focus mode**, plus your **device batteries**;
- the **media** tile;
- a **clock card** (it opens the clock panel);
- the **month calendar** (it opens your reminders; a dot marks days with something pending), with the **session** button (power) and the **settings** cog in its corner.

### Panels

Each one opens inside the notch, from the control center or with `pulsar call <name>`:

| Panel | What it does |
|---|---|
| Sound | the volume and mute; the output device and the microphone (level, mute, which one, and which apps are using it); a mixer with every app playing sound on its own slider (its icon mutes it) |
| Network | Ethernet and Wi-Fi tiles (the Wi-Fi one turns the radio on and off), live ping, loss, traffic and address, the Wi-Fi networks around (click to connect; a secured one asks for its password in place; connected or saved ones offer Disconnect and Forget), a speed test, the DNS provider |
| Bluetooth | tiles for the radio and a scan; paired devices (click to connect, ⋯ for Disconnect and Forget, their battery when they report it) and, while scanning, what is nearby (click to pair) |
| Power | the laptop battery (gauge, size, health, rate, time), every device battery as its own gauge (red when low), the power profile as three tiles |
| Clock | the time with seconds, a countdown **timer** and a **stopwatch** with laps |
| Reminders | reminders per day; give one a time and you get notified |
| Notifications | everything still around, grouped by app in piles like a phone's: click a pile to fan it out, "Show less" to stack it again, × to clear the app; actions, dismiss, clear all |
| Agents | your plan limits as liquid tubes on the left; on the right the sessions at work (the project, what it's doing, how long; click one to go to its terminal), a request waiting on you, and the last turn that ended |
| Wallpaper | pick a wallpaper from a folder (videos too, when that's on: they play in mpvpaper, paused while hidden); it changes as you move through the grid (arrows or clicks), and the colors (Tracing or Matugen) are there too; double-click the desktop to open it |
| Session | the screensaver, the lock screen, suspend, log out, restart and shut down (the last three ask for a second click) |

A few details:

- **Timer**: double-click the time to type a new one. Digits enter from the right, like a microwave: `201` becomes `2:01`. It keeps running if the shell restarts, and when it ends it rings and resets to the time you set.
- **Pomodoro**: the Pomodoro pill on the timer card starts one: 25 min of focus, a 5 min break, and a 15 min long break after every 4 focus sessions (all adjustable in Settings → General). Each phase starts by itself when the last ends, with the timer's chime and a notification; the card shows the phase and where you are in the set, ⏭ skips to the next phase and ■ stops.
- **Reminders**: the time field formats itself as you type (`930` becomes `09:30`).

### The launcher

`pulsar call launcher` turns the notch into a search box over your apps. Type to filter, use ↑/↓ or Tab to move (the list wraps round), press Enter or → to launch, ← for an app's menu, and Esc to close (the launcher shows these at the bottom, as keycaps). Moving the mouse selects the app under it; once you press a key the keyboard leads, until the mouse moves again. The apps you use most come first.

Right-click an app to **rename** it (the new name is an alias that only exists in the launcher) or to **hide** it. Hidden apps are listed in Settings → Launcher, where **Show** brings them back. A small logo on each app tells where it comes from: Flatpak, Steam, AppImage, Snap… Apps from your system's own package manager (Nix on NixOS, pacman on Arch…) get one too if you turn on "Also for … apps" in Settings → Launcher.

It is also a **calculator**: type a sum (`12*(3+4)`, `200*15%`, `2^10`, `sqrt(2)`, `5!`, `2pi`…) and its answer shows above the apps, selected; Enter copies it and closes the launcher, ↓ goes down to the apps. It knows + − × ÷ ^ %, parentheses, `pi`, `e`, factorials and the usual functions (`sqrt`, `sin`, `cos`, `tan`, `ln`, `log`, `abs`, `round`…). App names never turn into answers. It can be turned off in Settings → Launcher.

And it runs **commands**, behind `/`. Type `/` and the list shows the modules; keep typing to narrow them (`/vo`), and Enter (or Tab) opens one: the field reads `/volume ` and the list becomes its subcommands, narrowed by what you type next (or given an argument). Enter runs one; the dangerous ones ask for a second Enter. Esc goes back a step (a module → the modules → the apps).

| Module | Subcommands |
|---|---|
| `/session` | Lock, Screensaver, Suspend, Log out, Restart, Shut down; typing a name finds them straight from `/` (`/lo` → Lock, Log out); the last three ask for a second Enter |
| `/time` (`/timer`, `/pomodoro`, `/event`) | a length starts a countdown (`5m`, `90s`, `1:30`); 1, 5, 10, 25 min; Pomodoro (Skip / Stop while one runs); anything else is a reminder: `/time Call mom 18:30`, `/time tomorrow 9am Dentist` |
| `/web` (`/google`, `/g`) | type a search: it opens in your browser |
| `/wallpaper` | opens the wallpaper picker (the colors, Tracing or Matugen, are there too) |
| `/settings` | every settings page: it opens the settings app there |

### Pills

Pills slide out of the notch for what's going on right now. All of them share one look: a black pill with a round badge.

| Pill | Shows |
|---|---|
| **Media** | the album art turning like a record, an equalizer that becomes ‖ when paused. Click it to grow it into the player: the cover, the controls, the progress with the time left, the line being sung (when the song has synced lyrics), ♥ for a Spotify song, and **Lyrics**, **Up next** and **Library**, which open the music library on the notch. Scroll on it to skip tracks. |
| **Timer** | a ring with the countdown (or the stopwatch's current minute) and the time. Click it to open the clock panel. |
| **Agent** | while Claude works: what it's doing (*Editing Island.qml*, *Running nix*), with the turn's time at the end (and *×2* when two agents work); with a task list, a ring around the badge fills as steps get done. Waiting for your permission: *Needs you · Bash*. Finished: the project and its last message for a moment; click it to go back to that terminal. Otherwise a click shows the task's progress. |

Every panel, including what a pill opens, stays open until you click outside it or press Esc, even if the pointer wanders off.

At most **two** pills show at a time (one to three in the settings). When there are more, the more important ones win: Pulsar weighs what each is doing (in use, waiting on you, time running out, playing or paused, something that just happened) plus your own Low/Normal/High per pill in Settings → Island. An agent waiting for your permission beats music that is paused; a timer's last minute rises. `pulsar call pills` shows the ranking and why.

### Music library

**Lyrics**, **Up next** and **Library** in the player open the music library on the notch, with tabs:
- **Lyrics**: the song's lyrics, the line being sung lit and kept in the middle; click a line to jump there. They come from [LRCLIB](https://lrclib.net) (free, no account), for any player.
- **Up next**: your Spotify queue.
- **Playlists**: Liked Songs and your playlists.
- **For you**: what you've had on repeat lately, your top artists, and what you played recently.
- **Search**: songs on Spotify; **+** puts one next in the queue.

On the right the cover turns on a big cookie, with ♥. Underneath are shuffle, the controls, repeat, the progress and the volume. Everything but Lyrics needs Spotify (below). Playing something from the library needs Premium.

### Spotify

Pulsar can connect to your Spotify account (Settings → Media → Spotify). Spotify only lets an app reach your account through an app *you* register, so the first time takes about two minutes:

1. **Open dashboard** and create an app on Spotify's developer dashboard (free). Pick *Web API*.
2. Paste the **Redirect URI** Pulsar shows (`http://127.0.0.1:8974/callback`; **Copy** puts it on the clipboard) into the app's settings.
3. Copy the app's **Client ID** (at the top of its page) into Pulsar.
4. **Sign in**: your browser opens Spotify's page; allow Pulsar and you're done. Your name, picture and whether the account is Premium are found on their own.

The sign-in uses PKCE, the way meant for apps on your own computer: no client secret, and the tokens stay in Pulsar's state folder (`spotify.json`, readable only by you), renewed on their own. **Sign out** forgets them. Playing things from Pulsar (a playlist, the queue) needs Premium: Spotify allows that only to Premium accounts.

### Notifications

Pulsar is your notification server. A new notification turns the notch into a card for a few seconds, in one row like an incoming call: the sender's picture (with the app's icon on its corner), the title with the app and the time, two lines of text, and its buttons at the end. Critical ones get a red ring.

- hovering it keeps it open;
- clicking it does what the notification is about (opens the conversation, the download…), or opens the notifications panel when there's nothing to do;
- right-clicking it puts it away (it stays in the panel);
- an app updating its notification (a progress, a download) keeps it on screen a little longer;
- a long text stays a little longer, to read it;
- a burst doesn't trample itself: another from the same app takes the card's place and counts (*+2*), one from another app waits its turn.

New notifications play a soft sound. They are kept until you dismiss them, even across restarts.

### Focus mode

Turn focus mode on from the control center tile or with `pulsar call focus`. While it's on:

- pills tuck back into the notch and leave a thin arc; hover the arc to bring the pill out;
- notifications arrive quietly in the panel, with no card and no sound;
- an agent waiting for your permission still shows.

### Lock screen and screensaver

Pulsar has its own **lock screen** (`pulsar call lock`, or Lock in the session panel): the wallpaper blurred, the time, and a password field (your login password, checked through PAM). Suspend locks first, so the computer wakes up to it. If the shell crashes while locked, niri stays locked and Pulsar comes back to the lock screen by itself (the service restarts it).

The **screensaver** (`pulsar call screensaver`) dims the wallpaper and lets it drift slowly, with the time gliding around the screen; any key, click or mouse move ends it.

### System authorization

Pulsar is the polkit agent. When something asks for your password (`pkexec`, a settings tool…), the notch turns into a password prompt: Enter to authenticate, Esc to cancel.

## Your apps follow the colors

Pulsar can color the rest of your desktop along with itself, through [matugen](https://github.com/InioX/matugen) and the templates in `shell/matugen/`: kitty, niri's focus ring and borders, GTK 3/4 apps, Zed, Vesktop and fish. With the **Tracing** theme they get the fixed Tracing palette; with **Matugen**, a palette from your wallpaper (the same one the shell uses), again every time it changes. In Settings → General, **Intensity** sets how strongly it takes the wallpaper's colors (Soft, Vivid, Playful) and **Accent** whether highlights use the wallpaper's own color or a softer pastel. **Pure black (OLED)** keeps the background fully black (pixels off) and lets only the elements carry the colors. Each template writes a colors file next to the app's config (see `shell/matugen/config.toml`); the app's own config has to include it (e.g. `include colors.conf` in kitty, `include optional=true "colors.kdl"` in niri). Turn it off in Settings → General → "Color the desktop too".

## Settings

The cog in the control center (in the calendar's top-right corner) opens the settings in a window of their own (a normal window: niri places it like any app, and you can float it), or run `pulsar call settings`. Pages are grouped on the left, a search narrows the page you're on, and the pages that change how things look show a live preview with your wallpaper. Every change applies at once and is kept.

| Page | What you can change |
|---|---|
| General | the design style (Pulsar, or a trial of Vercel's Geist, which brings racing details), the colors (Tracing, or Matugen: a palette from your wallpaper), whether your apps follow those colors too, the 24-hour clock, the first day of the week, the terminal for terminal apps, the pomodoro's lengths |
| Island | which monitors have the shell (with only one on, everything opens there, wherever the focus is; if it gets unplugged, the shell moves to a monitor that is left), the notch height, its border, how soon it peeks on hover, how soon the hover peek closes when the pointer leaves (panels stay until Esc or a click outside), how many pills show at once (1–3) |
| Workspaces | a name for each workspace position (1, 2, 3…), per monitor when you have more than one; switching to a named one shows its name on a cookie that rolls across the bottom of the screen for a second (Name on switch) |
| Motion | the animation speed (brisk, normal, calm), or reduce motion |
| Notifications | how long a pop-up shows, how long they're kept, clear all, each sound on or off, focus mode and what it does (tuck the pills, hold notifications, let critical ones through) |
| Media | whether the media pill stays while paused |
| Launcher | whether the apps you use most come first, the source logos, the calculator, the hidden apps (to bring back) |
| Wallpaper | the current one, the pictures folder, the crossfade, video wallpapers, the picker |
| Agents | connect or disconnect Claude Code, answer permission requests in the notch or in the terminal, plan usage from your login, how long the finished message shows |
| About | the version number, where Pulsar and its saved state live, an easter egg (*Snowflakes*: every cookie becomes the NixOS logo); reset every setting to its default |

Rows marked **soon** are planned and not there yet: weather, accent color, language, lyrics, a calculator, web search and clipboard history in the launcher, a wallpaper slideshow, other coding agents, and whole pages for **Display** (night light, brightness, where pop-ups appear), **Power & idle** (dim, lock and suspend timers, a low battery warning) and **Shortcuts** (setting keys from Pulsar).

## The `pulsar` command

`shell/bin/pulsar` is Pulsar's command line. Put it on your `PATH` (in fish: `fish_add_path /path/to/this/repo/shell/bin`), then:

```sh
pulsar call <command> [argument]
pulsar help                       # list the commands
pulsar start | restart | stop | run # start, restart or stop it (run: in the foreground)
```

| Command | Does |
|---|---|
| `launcher`, `dashboard`, `notifications`, `agents`, `wallpaper`, `clock`, `reminders`, `sound`, `network`, `bluetooth`, `power`, `settings` | toggle that view on the focused monitor (`open` or `close` forces one way) |
| `media`, `agent` | grow that pill into its view (while the pill shows) |
| `close` | close whatever is open |
| `focus [on\|off\|toggle]` | focus mode (toggles by default) |
| `volume [up\|down\|+N\|-N\|0-100\|mute]` | the output volume: 5 % steps, any step, a set level, or mute (toggles); empty prints it |
| `mic [up\|down\|+N\|-N\|0-100\|mute]` | the microphone, the same way |
| `brightness [up\|down\|+N\|-N\|0-100]` | the focused monitor's brightness over DDC/CI (external monitors; needs `programs.pulsar.ddc`, on by default, and DDC/CI on in the monitor's menu); empty prints it |
| `monitors [off\|on]` | turn the screens off, like niri's power-off-monitors (any key or pointer move wakes them) |
| `session` | toggle the session panel |
| `screensaver`, `lock` | start the screensaver; lock the screen |
| `suspend`, `logout`, `reboot`, `shutdown` | suspend (locking first), log out of niri, restart, shut down: at once, no confirmation |
| `play [toggle\|next\|prev\|+N\|-N\|player]` | the media pill's player: play/pause (default), next, previous, seek N seconds, or switch player |
| `timer [5m\|90s\|1h\|1:30\|+N\|-N\|toggle\|reset]` | the countdown: a duration sets it and starts it; +N / -N minutes; empty prints it |
| `stopwatch [toggle\|lap\|reset\|time]` | the stopwatch (toggles by default; `time` prints it) |
| `pomodoro [start\|stop\|skip]` | the pomodoro; empty prints where it is |
| `remind [HH:mm] <text>` | a reminder for today (a time makes it notify) |
| `remind-prompt` | open a prompt in the notch to write a reminder (today or tomorrow, optional time) |
| `launcher <text>` | open the launcher already searching for the text |
| `notifications clear` | dismiss every notification |
| `bluetooth [on\|off]` | turn the Bluetooth adapter on or off (no argument: toggle the panel) |
| `wifi [on\|off\|toggle]` | the Wi-Fi radio (toggles by default) |
| `theme [tracing\|matugen]` | Tracing colors, or a Material You palette matugen makes from your wallpaper |
| `wallpaper-set <path>` | set the wallpaper |
| `wallpaper-dir <folder>` | choose the wallpapers folder |
| `wallpaper-get` | print the current wallpaper |
| `wallpaper-next`, `wallpaper-prev`, `wallpaper-random` | the next, previous or a random picture from the folder |
| `pills` | the pills' priority right now, and why |
| `status` | the shell's state, as JSON |

## Keybindings

Pulsar has no keybindings of its own; niri runs `pulsar`. For example, in `~/.config/niri/config.kdl`:

```kdl
binds {
    Mod+Space { spawn "pulsar" "call" "launcher"; }
    Mod+C     { spawn "pulsar" "call" "dashboard"; }
    Mod+N     { spawn "pulsar" "call" "notifications"; }
    Mod+F     { spawn "pulsar" "call" "focus"; }
    Mod+R     { spawn "pulsar" "call" "remind-prompt"; }

    XF86AudioRaiseVolume  allow-when-locked=true { spawn "pulsar" "call" "volume" "up"; }
    XF86AudioLowerVolume  allow-when-locked=true { spawn "pulsar" "call" "volume" "down"; }
    XF86AudioMute         allow-when-locked=true { spawn "pulsar" "call" "volume" "mute"; }
    XF86AudioMicMute      allow-when-locked=true { spawn "pulsar" "call" "mic" "mute"; }
    XF86AudioPlay         { spawn "pulsar" "call" "play"; }
    XF86AudioNext         { spawn "pulsar" "call" "play" "next"; }
    XF86AudioPrev         { spawn "pulsar" "call" "play" "prev"; }
    XF86MonBrightnessUp   { spawn "pulsar" "call" "brightness" "up"; }
    XF86MonBrightnessDown { spawn "pulsar" "call" "brightness" "down"; }
}
```

## Coding agents (Claude Code)

When Claude Code is installed, Pulsar connects to it on its own:

- **The agent pill** shows while Claude works and says what it's doing (*Editing Island.qml*), says *Needs you* when it waits for a permission, and when a turn ends shows the project with the last message. Away from that terminal it chimes and stays a few seconds, and a click takes you back to the terminal window; when you're already looking at it, it only nods. Otherwise a click shows the task's progress (when Claude keeps a task list).
- **Permission requests** appear in the notch with **Allow**, **Deny** and **Terminal**. *Terminal* also brings up the session's terminal window. When Claude asks you a question, the notch shows it with its options as buttons: a click answers (several at once: pick them, then *Done*), one question at a time, and Claude gets your answer without the terminal. Pulsar never decides for you: *Terminal*, ignoring the card for 5 minutes, or Pulsar not running all leave the question to Claude Code's own prompt.
- **Plan usage**: how much of your 5-hour and weekly limits is left, as liquid tubes in the agents panel. A ring around the agents button shows the tightest one.

How the connection works:

- It's made of Claude Code hooks and a status line, which Pulsar adds to `~/.claude/settings.json` while you're signed in and removes when you sign out.
- Your other settings are kept, and the original file is saved as `settings.json.before-shell` the first time.
- A status line of your own is never replaced.
- Not signed in? The agents panel offers **Sign in**, which opens Claude Code in a terminal.

## Privacy and what is stored

- **Your Claude login.** Pulsar sees whether you're signed in by the credentials file's *name* only. It reads your login only after you say yes to the one-time question in the notch, and only to ask Anthropic for your usage; the token is never logged or written anywhere. Without that yes, the usage still comes from Claude Code's own status line, which needs no login.
- **What Pulsar keeps** (under `~/.local/state/quickshell/by-shell/pulsar/`): your settings, wallpaper choice, timers, reminders, launcher counts, aliases and hidden apps, notifications, focus mode, and your agent choices, and your Spotify sign-in.
- **Temporary state** (under `$XDG_RUNTIME_DIR/shell-agents/`, gone after a reboot): which agent sessions are working, their task lists, and pending permission requests.

## Troubleshooting

- **Something didn't update after editing a file.** Hot reload sometimes misses changes; restart Pulsar.
- **`pulsar: the shell isn't running`.** Start it with `qs -p /path/to/this/repo/shell`.
- **No plan usage in the agents panel.** Anthropic limits how often usage can be checked. The panel says so and retries later, and Claude Code's status line fills it in as you work.
- **The agent pill doesn't show.** Check `pulsar call agents`. If it says *Not signed in*, sign in to Claude Code. Sessions started before Pulsar connected don't report; start a new one.
- **Notifications or the password prompt don't appear.** Another notification daemon or polkit agent is probably running; stop it and restart Pulsar.
