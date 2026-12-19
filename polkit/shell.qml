import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import M3Shapes
import "."

ShellRoot {
    id: root

    PolkitAgent {
        id: polkitAgent
    }

    property var activeFlow: polkitAgent.flow
    property bool hasError: false

    onActiveFlowChanged: {
        hasError = false;
        if (activeFlow !== null) {
            passwordInput.text = "";
            passwordInput.forceActiveFocus();
        }
    }

    Connections {
        target: root.activeFlow

        function onAuthenticationFailed() {
            root.hasError = true;
            passwordInput.text = "";
            errorShake.start();
            errorTimer.restart();
        }

        function onAuthenticationSucceeded() {
            root.hasError = false;
            passwordInput.text = "";
        }
    }

    Timer {
        id: errorTimer
        interval: 400
        onTriggered: root.hasError = false
    }
    

    PanelWindow {
        id: authWindow
        visible: root.activeFlow !== null
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        
        // Backdrop: click to cancel
        Rectangle {
            anchors.fill: parent
            color: "transparent"

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (root.activeFlow) {
                        root.activeFlow.cancelAuthenticationRequest();
                    }
                }
            }
        }

        // Left inverted corner attached to main card top-left
        Shape {
            id: leftcorner
            width: 30 
            height: 30
            rotation: -90

            anchors.right: main.left
            anchors.bottom: main.top
            anchors.bottomMargin: -30

            ShapePath {
                strokeWidth: 0
                fillColor: Colors.md3.surface_container
                startX: leftcorner.width
                startY: 0

                PathArc {
                    x: 0
                    y: leftcorner.width
                    radiusX: leftcorner.width
                    radiusY: leftcorner.width
                }

                PathLine {
                    x: leftcorner.width
                    y: leftcorner.width
                }

                PathLine {
                    x: leftcorner.width
                    y: 0
                }
            }
        }

        // Right inverted corner attached to main card top-right
        Shape {
            id: rightcorner
            width: 30
            height: 30
            rotation: 90
            anchors.left: main.right
            anchors.bottom: main.top
            anchors.bottomMargin: -30

            ShapePath {
                strokeWidth: 0
                fillColor: Colors.md3.surface_container

                startX: 0
                startY: 0

                PathArc {
                    x: rightcorner.width
                    y: rightcorner.width
                    radiusX: rightcorner.width
                    radiusY: rightcorner.width
                    direction: PathArc.Counterclockwise
                }

                PathLine {
                    x: 0
                    y: rightcorner.width
                }

                PathLine {
                    x: 0
                    y: 0
                }
            }
        }

        // Dialog Card
        Rectangle {
            id: main
            anchors.top: parent.top
            anchors.topMargin: 0 // Space from top screen edge / top bar
            anchors.horizontalCenter: parent.horizontalCenter
            width: 450
            height: contentLayout.implicitHeight + 56
            radius: 32
            topRightRadius: 0
            topLeftRadius: 0
            color: Colors.md3.surface_container

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: contentLayout
                anchors {
                    fill: parent
                    margins: 28
                }
                spacing: 16
                RowLayout {
                    spacing: 140
                    Text {
                        text: "Authentication Required"
                        color: Colors.md3.primary
                        font.pixelSize: 18
                        font.bold: true
                    }
                    Text {
                        id: infoIcon
                        text: "󰋼"
                        color: Colors.md3.primary
                        font.pixelSize: 16

                        MouseArea {
                            id: mouseArea
                            anchors.fill: parent
                            hoverEnabled: true
                        }
                        ToolTip {
                            id: infoTooltip
                            visible: mouseArea.containsMouse
                            text: root.activeFlow.message

                            contentItem: ColumnLayout {
                                spacing: 4
                                Layout.leftMargin: 16
                                Layout.rightMargin: 16
                                Layout.topMargin: 12
                                Layout.bottomMargin: 12

                                Text {
                                    text: "<b>Reason</b>"
                                    color: Colors.md3.on_surface_variant
                                }
                                Text {
                                    text: infoTooltip.text
                                    color: Colors.md3.on_surface_variant
                                }
                            }

                            background: Rectangle {
                                color: Colors.md3.surface_container_highest
                                radius: 8
                            }
                        }              

                    }
                
                }
                // Shake wrapper
                Item {
                    id: shakeWrapper
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: passwordInput.width
                    Layout.preferredHeight: passwordInput.height
                    Layout.topMargin: 10
                    Layout.bottomMargin: 10

                    transform: Translate {
                        id: shakeTranslate
                    }

                    SequentialAnimation {
                        id: errorShake
                        NumberAnimation { target: shakeTranslate; property: "x"; to: 12; duration: 45 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: -12; duration: 45 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: 8; duration: 45 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: -8; duration: 45 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: 4; duration: 45 }
                        NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 45 }
                    }

                    TextField {
                        id: passwordInput

                        implicitWidth: 380
                        padding: 10
                        anchors.centerIn: parent
                        focus: true
                        enabled: root.activeFlow !== null && root.activeFlow.isResponseRequired
                        echoMode: root.activeFlow && !root.activeFlow.responseVisible ? TextInput.Password : TextInput.Normal
                        inputMethodHints: Qt.ImhSensitiveData
                        
                        leftPadding: 20
                        rightPadding: 20
                        width: Math.max(380, contentWidth * 2 + leftPadding + rightPadding)
                        color: "transparent"
                        cursorVisible: false
                        horizontalAlignment: TextInput.AlignHCenter

                        onAccepted: {
                            if (root.activeFlow && root.activeFlow.isResponseRequired && text.length > 0) {
                                root.activeFlow.submit(text);
                            }
                        }

                        background: Rectangle {
                            color: root.hasError ? Colors.md3.error : Colors.md3.surface_container_high
                            radius: 32

                            Behavior on color {
                                ColorAnimation { duration: 150 }
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 8

                                Repeater {
                                    model: 32

                                    delegate: MaterialShape {
                                        id: textShape

                                        property var roundedShapes: [
                                            MaterialShape.Square,
                                            MaterialShape.Arch,
                                            MaterialShape.Oval,
                                            MaterialShape.Sunny,
                                            MaterialShape.Cookie4Sided,
                                            MaterialShape.Ghostish,
                                            MaterialShape.Gem
                                        ]

                                        function randomizeShape() {
                                            const choices = roundedShapes.filter((s) => s !== shape);
                                            shape = choices[Math.floor(Math.random() * choices.length)];
                                        }

                                        width: 12
                                        height: 12
                                        color: root.hasError ? Colors.md3.error : Colors.md3.primary
                                        shape: MaterialShape.Circle
                                        visible: index < passwordInput.text.length
                                        scale: visible ? 1 : 0
                                        rotation: visible ? 0 : 180

                                        onVisibleChanged: {
                                            if (visible) {
                                                randomizeShape();
                                            }
                                        }

                                        Behavior on scale {
                                            SpringAnimation {
                                                spring: 10
                                                damping: 0.7
                                                mass: 5
                                            }
                                        }

                                        Behavior on rotation {
                                            RotationAnimation {
                                                duration: 500
                                                direction: RotationAnimation.Counterclockwise
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        cursorDelegate: Item {}

                        Behavior on width {
                            SpringAnimation {
                                spring: 5.0
                                damping: 0.3
                                mass: 1.0
                            }
                        }
                    }
                }
            }
        }
    }
}
