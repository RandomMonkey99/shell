import Quickshell
import "Settings.qml"
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes

// qmllint disable uncreatable-type
Scope {
    id: border

    property real borderWidth: 10
    property real cornerRadius: 25
    property color borderColor: Colors.md3.surface_container

    // --------------------------------------------------
    // Layer configuration
    // --------------------------------------------------

    Connections {
        target: Quickshell

        function onReloadCompleted() {
            Quickshell.inhibitReloadPopup()
        }

        function onReloadFailed(error) {
            Quickshell.inhibitReloadPopup()
        }
    }

    

    // --------------------------------------------------
    // Left edge
    // --------------------------------------------------

    PanelWindow {
        id: left

        anchors {
            top: true
            left: true
            bottom: true
        }

        WlrLayershell.layer: WlrLayer.Overlay

        implicitWidth: border.borderWidth
        color: border.borderColor
    }

    // --------------------------------------------------
    // Bottom edge
    // --------------------------------------------------

    PanelWindow {
        id: bottom

        anchors {
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Overlay

        implicitHeight: border.borderWidth
        color: border.borderColor
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 1200
            height: parent.height
            color: "transparent"
            HoverHandler {
                onHoveredChanged: {
                    if (hovered) {
                        Quickshell.execDetached(["qs", "-c", "launcher", "ipc", "call", "launcher", "open"])
                    }
                }
            }
        }
    }

    // --------------------------------------------------
    // Right edge
    // --------------------------------------------------

    PanelWindow {
        id: right

        anchors {
            top: true
            right: true
            bottom: true
        }

        WlrLayershell.layer: WlrLayer.Overlay

        implicitWidth: border.borderWidth
        color: border.borderColor
    }

    // --------------------------------------------------
    // Top-left corner
    // --------------------------------------------------

    PanelWindow {
        id: topLeftCorner

        anchors {
            top: true
            left: true
        }

        WlrLayershell.layer: WlrLayer.Overlay

        implicitWidth: border.cornerRadius
        implicitHeight: border.cornerRadius

        color: "transparent"
        
        Shape {
            anchors.fill: parent

            ShapePath {
                strokeWidth: 0
                fillColor:  Colors.md3.surface_container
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

    // --------------------------------------------------
    // Top-right corner
    // --------------------------------------------------

    PanelWindow {
        id: topRightCorner

        anchors {
            top: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Overlay

        implicitWidth: border.cornerRadius
        implicitHeight: border.cornerRadius

        color: "transparent"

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

    // --------------------------------------------------
    // Bottom-left corner
    // --------------------------------------------------

    PanelWindow {
        id: bottomLeftCorner

        anchors {
            bottom: true
            left: true
        }

        WlrLayershell.layer: WlrLayer.Overlay

        implicitWidth: border.cornerRadius
        implicitHeight: border.cornerRadius

        color: "transparent"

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

    // --------------------------------------------------
    // Bottom-right corner
    // --------------------------------------------------

    PanelWindow {
        id: bottomRightCorner

        anchors {
            bottom: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Overlay

        implicitWidth: border.cornerRadius
        implicitHeight: border.cornerRadius

        color: "transparent"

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
