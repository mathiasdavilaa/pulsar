import QtQuick
import Quickshell
import qs.config
import qs.services

// The settings app's own window (after Umbra's): a normal window, not a view in the notch,
// so niri places it like any other app (tiled; float it or not with your own niri keys).
// ShellState.openSettings() shows it (the control center's cog, `/settings` in the
// launcher, `pulsar call settings`). Closing it (its ×, Esc, or niri's own close) puts
// ShellState.settingsOpen back to false.
FloatingWindow {
    id: win

    title: "Pulsar Settings"
    visible: ShellState.settingsOpen
    implicitWidth: 1120
    implicitHeight: 740
    minimumSize: Qt.size(760, 520)
    color: Appearance.m3.surfaceContainerLowest

    onVisibleChanged: if (!visible) ShellState.settingsOpen = false

    SettingsView {
        anchors.fill: parent
        output: ShellState.settingsOutput || Quickshell.screens[0]?.name || ""
        onCloseRequested: ShellState.settingsOpen = false
    }
}
