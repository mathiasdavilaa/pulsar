import QtQuick
import qs.config

// Small spaced capitals in Geist Mono: section labels ("PAIRED") and the playful
// subtitles under panel titles ("DRAINING WATTS"). In the Geist style a quiet
// sentence-case label in the sans instead (Geist doesn't shout its labels).
StyledText {
    font.family: Appearance.geist ? Appearance.font.family : Appearance.font.mono
    font.pixelSize: Appearance.geist ? 12 : 10
    font.weight: Appearance.geist ? Font.Medium : Font.DemiBold
    font.letterSpacing: Appearance.geist ? 0 : 1.4
    font.capitalization: Appearance.geist ? Font.MixedCase : Font.AllUppercase
    color: Appearance.m3.surfaceVariantFg
}
