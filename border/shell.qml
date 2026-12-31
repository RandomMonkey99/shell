import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "Settings.qml"

// qmllint disable uncreatable-type
Scope {
    // --------------------------------------------------
    // Layer configuration
    // --------------------------------------------------
    // --------------------------------------------------
    // Left edge
    // --------------------------------------------------
    // --------------------------------------------------
    // Bottom edge
    // --------------------------------------------------
    // --------------------------------------------------
    // Right edge
    // --------------------------------------------------
    // --------------------------------------------------
    // Top-left corner
    // --------------------------------------------------
    // --------------------------------------------------
    // Top-right corner
    // --------------------------------------------------
    // --------------------------------------------------
    // Bottom-left corner
    // --------------------------------------------------
    // --------------------------------------------------
    // Bottom-right corner
    // --------------------------------------------------

    id: border

    property real borderWidth: 10
    property real cornerRadius: 25
    property color borderColor: Colors.md3.surface_container

    Connections {
        function onReloadCompleted() {
            Quickshell.inhibitReloadPopup();
        }

        function onReloadFailed(error) {
            Quickshell.inhibitReloadPopup();
        }

        target: Quickshell
    }

    PanelWindow {
        id: left

        WlrLayershell.layer: WlrLayer.Overlay
        implicitWidth: border.borderWidth
        color: border.borderColor

        anchors {
            top: true
            left: true
            bottom: true
        }

    }

    PanelWindow {
        id: bottom

        WlrLayershell.layer: WlrLayer.Overlay
        implicitHeight: border.borderWidth
        color: border.borderColor

        anchors {
            bottom: true
            left: true
            right: true
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 1200
            height: parent.height
            color: "transparent"

            HoverHandler {
                onHoveredChanged: {
                    if (hovered)
                        Quickshell.execDetached(["qs", "-c", "launcher", "ipc", "call", "launcher", "open"]);

                }
            }

        }

    }

    PanelWindow {
        id: right

        WlrLayershell.layer: WlrLayer.Overlay
        implicitWidth: border.borderWidth
        color: border.borderColor

        anchors {
            top: true
            right: true
            bottom: true
        }

    }

    PanelWindow {
        id: topLeftCorner

        WlrLayershell.layer: WlrLayer.Overlay
        implicitWidth: border.cornerRadius
        implicitHeight: border.cornerRadius
        color: "transparent"

        anchors {
            top: true
            left: true
        }

        Shape {
            anchors.fill: parent

            ShapePath {
                strokeWidth: 0
                fillColor: Colors.md3.surface_container
                startX: 0
                startY: border.cornerRadius

                PathArc {
                    x: border.cornerRadius
                    y: 0
                    radiusX: border.cornerRadius
                    radiusY: border.cornerRadius
                    direction: PathArc.Clockwise
                }

                PathLine {
                    x: 0
                    y: 0
                }

                PathLine {
                    x: 0
                    y: border.cornerRadius
                }

            }

        }

    }

    PanelWindow {
        id: topRightCorner

        WlrLayershell.layer: WlrLayer.Overlay
        implicitWidth: border.cornerRadius
        implicitHeight: border.cornerRadius
        color: "transparent"

        anchors {
            top: true
            right: true
        }

        Shape {
            anchors.fill: parent

            ShapePath {
                strokeWidth: 0
                fillColor: Colors.md3.surface_container
                startX: 0
                startY: 0

                PathArc {
                    x: border.cornerRadius
                    y: border.cornerRadius
                    radiusX: border.cornerRadius
                    radiusY: border.cornerRadius
                    direction: PathArc.Clockwise
                }

                PathLine {
                    x: border.cornerRadius
                    y: 0
                }

                PathLine {
                    x: 0
                    y: 0
                }

            }

        }

    }

    PanelWindow {
        id: bottomLeftCorner

        WlrLayershell.layer: WlrLayer.Overlay
        implicitWidth: border.cornerRadius
        implicitHeight: border.cornerRadius
        color: "transparent"

        anchors {
            bottom: true
            left: true
        }

        Shape {
            anchors.fill: parent

            ShapePath {
                strokeWidth: 0
                fillColor: Colors.md3.surface_container
                startX: border.cornerRadius
                startY: border.cornerRadius

                PathArc {
                    x: 0
                    y: 0
                    radiusX: border.cornerRadius
                    radiusY: border.cornerRadius
                    direction: PathArc.Clockwise
                }

                PathLine {
                    x: 0
                    y: border.cornerRadius
                }

                PathLine {
                    x: border.cornerRadius
                    y: border.cornerRadius
                }

            }

        }

    }

    PanelWindow {
        id: bottomRightCorner

        WlrLayershell.layer: WlrLayer.Overlay
        implicitWidth: border.cornerRadius
        implicitHeight: border.cornerRadius
        color: "transparent"

        anchors {
            bottom: true
            right: true
        }

        Shape {
            anchors.fill: parent

            ShapePath {
                strokeWidth: 0
                fillColor: Colors.md3.surface_container
                startX: 0
                startY: border.cornerRadius

                PathLine {
                    x: border.cornerRadius
                    y: border.cornerRadius
                }

                PathLine {
                    x: border.cornerRadius
                    y: 0
                }

                PathArc {
                    x: 0
                    y: border.cornerRadius
                    radiusX: border.cornerRadius
                    radiusY: border.cornerRadius
                    direction: PathArc.Clockwise
                }

            }

        }

    }

}
