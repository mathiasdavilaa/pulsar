import QtQuick
import Quickshell.Widgets
import qs.services

// Icon of a niri app_id, resolved through its desktop entry.
IconImage {
    property string appId: ""
    property int size: 18

    implicitSize: size
    source: appId && Apps.revision >= 0 ? Apps.icon(appId) : ""
    asynchronous: true
}
