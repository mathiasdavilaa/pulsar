import QtQuick
import qs.config

// 1px divider (Tracing separates regions with lines, not fills).
Rectangle {
    property bool vertical: false
    implicitWidth: vertical ? 1 : 0
    implicitHeight: vertical ? 0 : 1
    color: Appearance.tracing.surface1
}
