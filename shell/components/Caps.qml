import QtQuick
import qs.config

// Small spaced capitals in Geist Mono: section labels ("PAIRED") and the playful
// subtitles under panel titles ("DRAINING WATTS").
StyledText {
    font.family: Appearance.font.mono
    font.pixelSize: 10
    font.weight: Font.DemiBold
    font.letterSpacing: 1.4
    font.capitalization: Font.AllUppercase
    color: Appearance.m3.surfaceVariantFg
}
