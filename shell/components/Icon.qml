import QtQuick
import qs.config

// Nerd Font glyph. `code` is the codepoint (e.g. 0xF057E).
StyledText {
    property int code: 0

    text: code > 0 ? String.fromCodePoint(code) : ""
    font.family: Appearance.font.icons
    font.pixelSize: Appearance.font.icon
    horizontalAlignment: Text.AlignHCenter
}
