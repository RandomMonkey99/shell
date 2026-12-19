import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."
import QtQuick.Shapes

PanelWindow {
    id: root

    required property var notifications
    signal dismissed(int id)

    readonly property int cornerSize: 20
    readonly property bool hasNotifications: notificationList.count > 0

    anchors {
        top: true
        right: true
    }

    margins {
        top: 0
        right: 0
    }

    implicitWidth: 400
    implicitHeight: hasNotifications ? notificationList.contentHeight + 44 : 0
    color: "transparent"
    exclusiveZone: 0
    aboveWindows: true
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus:
        notifications.length > 0
            ? WlrKeyboardFocus.OnDemand
            : WlrKeyboardFocus.None

    // Concave scoop at top-left of backgroundPanel (flush against top edge)
    Shape {
        id: rightcorner
        width: root.cornerSize
        height: root.cornerSize
        visible: root.hasNotifications
        rotation: 90
        anchors {
            top: parent.top
            right: backgroundPanel.left
        }

        ShapePath {
            strokeWidth: 0
            fillColor: Colors.md3.surface_container

            startX: 0
            startY: 0

            PathLine {
                x: rightcorner.width
                y: 0
            }
            PathArc {
                x: 0
                y: rightcorner.height
                radiusX: rightcorner.width
                radiusY: rightcorner.height
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: 0
                y: 0
            }
        }
    }

    // Concave scoop below backgroundPanel (flush against right edge)
    Shape {
        id: bottomCorner
        width: root.cornerSize
        height: root.cornerSize
        visible: root.hasNotifications
        anchors {
            top: backgroundPanel.bottom
            right: parent.right
        }

        ShapePath {
            strokeWidth: 0
            fillColor: Colors.md3.surface_container

            startX: bottomCorner.width
            startY: 0

            PathLine {
                x: bottomCorner.width
                y: bottomCorner.height
            }
            PathArc {
                x: 0
                y: 0
                radiusX: bottomCorner.width
                radiusY: bottomCorner.height
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: bottomCorner.width
                y: 0
            }
        }
    }

    Rectangle {
        id: backgroundPanel
        anchors {
            fill: parent
            leftMargin: root.cornerSize
            bottomMargin: root.cornerSize
        }
        bottomLeftRadius: 16
        color: Colors.md3.surface_container
        visible: root.hasNotifications

        ListView {
            id: notificationList

            anchors {
                fill: parent
                margins: 12
            }
            spacing: 10
            model: root.notifications
            interactive: false

            delegate: NotificationItem {
                required property var modelData

                width: notificationList.width
                notification: modelData

                onDismissed: id => root.dismissed(id)
            }
        }
    }
}
