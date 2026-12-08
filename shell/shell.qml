//@ pragma Env QT_QPA_PLATFORMTHEME=
//@ pragma ShellId pulsar
// ShellId: one identity whatever the path (a Nix store path changes with every
// update), so the saved state, under statePath(), is always the same folder.
// Env: Quickshell finds no icons at all with a Qt platform theme set (terminals and
// the login session here set QT_QPA_PLATFORMTHEME=gtk3): cleared before Qt starts,
// whoever launches the shell.
import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.island
import qs.wallpaper

ShellRoot {
    // the desktop's apps follow the theme (see services/SystemColors.qml)
    Component.onCompleted: SystemColors.enabled

    // The palette is generated from the current wallpaper.
    Binding {
        target: Appearance
        property: "wallpaper"
        value: Wallpapers.currentStill // (a video wallpaper: its still)
    }

    Variants {
        model: Quickshell.screens
        Wallpaper {}
    }

    // before the islands, so it stays beneath them (see ClickCatcher)
    Variants {
        model: Quickshell.screens
        ClickCatcher {}
    }

    Variants {
        model: Quickshell.screens
        Island {}
    }

    // the screensaver, over everything on every monitor
    Variants {
        model: Quickshell.screens
        Screensaver {}
    }

    // the lock screen (one for the session; every monitor gets a surface)
    LockScreen {}

    // a named workspace's name, for a second after switching to it
    Variants {
        model: Quickshell.screens
        WorkspaceName {}
    }
}
