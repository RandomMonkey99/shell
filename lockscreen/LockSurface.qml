// qmllint disable import
import "./Colors.qml"
import M3Shapes
import QtQuick
import QtQuick.Controls.Fusion
import QtQuick.Layouts
import Quickshell.Wayland

Rectangle {
    id: root
    
    Component.onCompleted: {
    }    

    ParallelAnimation {
    id: unlockAnimation

    NumberAnimation {
        target: root
        property: "opacity"
        to: 0
        duration: 650
        easing.type: Easing.InOutCubic
    }

    NumberAnimation {
        target: clock
        property: "scale"
        to: 0.85
        duration: 650
        easing.type: Easing.InBack
    }

    NumberAnimation {
        target: passwordBox
        property: "scale"
        to: 0.7
        duration: 500
        easing.type: Easing.InBack
    }

    onFinished: {
        root.context.unlocked()
    }
}
    
    required property LockContext context
    readonly property ColorGroup colors: Window.active ? palette.active : palette.inactive
    property bool passwordWrong: false
    property bool unlockInProgress: false

    color: Colors.md3.surface_container
    opacity: 1
    // qmllint disable unqualified 
    Connections {
    target: pam

    function onCompleted(result) {
        if (result === PamResult.Failed) {
            root.passwordWrong = true;
        } else if (result === PamResult.Success) {
            root.unlockInProgress = true
            unlockAnimation.start()
        }
    }
}

    Button {
        text: ""
        onClicked: context.unlocked()
        opacity: 0

        HoverHandler {
            id: buttonhover
        }

    }
    MaterialShape {
        id: backgroundShape
        anchors.centerIn: parent
        width: 600
        height: 600
        color: Colors.md3.secondary_container
        shape: MaterialShape.Cookie7Sided
        RotationAnimation on rotation {
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: 7000   
        }
    }
    Column {
        id: clock

        property var date: new Date()
        visible: true
        anchors.centerIn: backgroundShape
        spacing: root.unlockInProgress ? 400 : passwordBox.visible ? -30 : -100
        
        Text {
            text: clock.date.getHours().toString().padStart(2, "0")
            font.pointSize: 130
            font.bold: true
            renderType: Text.NativeRendering
            color: root.context.showFailure ? Colors.md3.error : Colors.md3.primary
            anchors.horizontalCenter: parent.horizontalCenter
            transform: Translate {
                id: shakeTranslate
                x: 0
            }
        }

        Text {
            text: clock.date.getMinutes().toString().padStart(2, "0")
            font.pointSize: 130
            font.bold: true
            renderType: Text.NativeRendering
            color: root.context.showFailure ? Colors.md3.error : Colors.md3.primary
            anchors.horizontalCenter: parent.horizontalCenter
            transform: Translate {
                id: shakeTranslate2
                x: 0
            }
        }

        Timer {
            running: true
            repeat: true
            interval: 1000
            onTriggered: clock.date = new Date()
        }

        Behavior on spacing {
            SpringAnimation {
                spring: 7
                damping: 0.5
                mass: 3
            }

        }

    }

    TextField {
        id: passwordBox
        // Update the text in the context when the text in the box changes.
        readonly property var roundedShapes: [MaterialShape.Square, MaterialShape.Arch, MaterialShape.SemiCircle, MaterialShape.Oval, MaterialShape.Triangle, MaterialShape.Gem, MaterialShape.Sunny]

        function randomizeShape() {
            textShape.shape = roundedShapes[Math.floor(Math.random() * roundedShapes.length)];
        }

        implicitWidth: 400
        padding: 10
        anchors.centerIn: backgroundShape
        focus: true
        enabled: !root.context.unlockInProgress
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData
        onTextChanged: {
            root.context.currentText = this.text;
            randomizeShape();
        }
        visible: text.length > 0
        opacity: text.length > 0 ? 1 : 0
        leftPadding: 20
        rightPadding: 20
        width: contentWidth * 2 + leftPadding + rightPadding
        color: "transparent"
        cursorVisible: false
        horizontalAlignment: TextInput.AlignHCenter
        // Try to unlock when enter is pressed.
        onAccepted: root.context.tryUnlock()

        // 2. The shake animation sequence
        SequentialAnimation {
            id: shakeAnimation
            NumberAnimation { target: shakeTranslate; property: "x"; to: 12; duration: 45 }
            NumberAnimation { target: shakeTranslate; property: "x"; to: -12; duration: 45 }
            NumberAnimation { target: shakeTranslate; property: "x"; to: 8; duration: 45 }
            NumberAnimation { target: shakeTranslate; property: "x"; to: -8; duration: 45 }
            NumberAnimation { target: shakeTranslate; property: "x"; to: 4; duration: 45 }
            NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 45 }
        }
         SequentialAnimation {
            id: shakeAnimation2
            NumberAnimation { target: shakeTranslate2; property: "x"; to: 12; duration: 45 }
            NumberAnimation { target: shakeTranslate2; property: "x"; to: -12; duration: 45 }
            NumberAnimation { target: shakeTranslate2; property: "x"; to: 8; duration: 45 }
            NumberAnimation { target: shakeTranslate2; property: "x"; to: -8; duration: 45 }
            NumberAnimation { target: shakeTranslate2; property: "x"; to: 4; duration: 45 }
            NumberAnimation { target: shakeTranslate2; property: "x"; to: 0; duration: 45 }
        }

        // Update text across multiple monitors and trigger shake/error on failure
        Connections {
            target: root.context

            function onCurrentTextChanged() {
                passwordBox.text = root.context.currentText;
            }

            function onShowFailureChanged() {
                if (root.context.showFailure) {
                    shakeAnimation.start();
                    shakeAnimation2.start()
                }
            }
        }

        background: Rectangle {
            // Flash error color if showFailure is true
            color: root.context.showFailure ? Colors.md3.error : Colors.md3.surface_container_highest
            radius: 32

            Behavior on color {
                ColorAnimation { duration: 150 }
            }

            Row {
                anchors.centerIn: parent
                spacing: 8

                Repeater {
                    model: 64

                    delegate: MaterialShape {
                        id: textShape

                        property var roundedShapes: [MaterialShape.Square, MaterialShape.Arch, MaterialShape.Oval, MaterialShape.Sunny, MaterialShape.Cookie4Sided, MaterialShape.Ghostish, MaterialShape.Gem]

                        function randomizeShape() {
                            const choices = roundedShapes.filter((s) => {
                                return s !== shape;
                            });
                            shape = choices[Math.floor(Math.random() * choices.length)];
                        }

                        width: 12
                        height: 12
                        color: Colors.md3.primary
                        shape: MaterialShape.Circle
                        visible: index < passwordBox.text.length
                        scale: visible ? 1 : 0
                        rotation: visible ? 0 : 180
                        onVisibleChanged: {
                            if (visible)
                                randomizeShape();
                        }
                        animationDuration: 350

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

        cursorDelegate: Item {
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 500
            }
        }
        
        Behavior on width {
            SpringAnimation {
                spring: 5.0
                damping: 0.3
                mass: 1.0
            }
        }
    }
}
