
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: root

    required property var notifications
    signal dismissed(int id)

    anchors {
        top: true
        right: true
    }

    margins {
        top: 18
        right: 18
    }

    implicitWidth: 380
    implicitHeight: notificationColumn.implicitHeight
    color: "transparent" 
    exclusiveZone: 0
    aboveWindows: true
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus:
    notifications.length > 0
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None
    Column {
        id: notificationColumn

        width: parent.width
        spacing: 10

        Repeater {
            model: root.notifications

            delegate: NotificationItem {
                required property var modelData

                width: notificationColumn.width
                notification: modelData

                onDismissed: id => root.dismissed(id)
            }
        }
    }
}

