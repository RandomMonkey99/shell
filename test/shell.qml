import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import M3Shapes
import "./"

ShellRoot {
    property var currentShape: MaterialShape.Circle
    Process {
        id: copyProc
        readonly property string text: "MaterialShape {
            shape: %1
            width: 20
            height: 20
        }"
        command: ["wl-copy", text.args(mainShape.shape)]
        running: false
    }
    FloatingWindow {
        visible: true
        width: 480
        height: 640
        color: Colors.md3.surface_container
        Column {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 16

            // Main Display Area for the selected shape
            Item {
                width: parent.width
                height: 200

                MaterialShape {
                    id: mainShape
                    anchors.centerIn: parent
                    width: 150
                    height: 150
                    shape: root.currentShape
                    color: Colors.md3.primary
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            copyProc.running = true 
                            console.log("Copyed")
                        }
                    }
                }
            }
            Text {
        font.family: "Material Symbols Rounded"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: 16
        text: "terminal_2"
        color: Colors.md3.primary
    }
                Grid {
                    spacing: 10
                    anchors.horizontalCenter: parent.horizontalCenter
                    Repeater {
                        model: [
    { name: "Circle", shape: MaterialShape.Circle },
    { name: "Square", shape: MaterialShape.Square },
    { name: "Slanted", shape: MaterialShape.Slanted },
    { name: "Arch", shape: MaterialShape.Arch },
    { name: "Fan", shape: MaterialShape.Fan },
    { name: "Arrow", shape: MaterialShape.Arrow },
    { name: "SemiCircle", shape: MaterialShape.SemiCircle },
    { name: "Oval", shape: MaterialShape.Oval },
    { name: "Pill", shape: MaterialShape.Pill },
    { name: "Triangle", shape: MaterialShape.Triangle },
    { name: "Diamond", shape: MaterialShape.Diamond },
    { name: "ClamShell", shape: MaterialShape.ClamShell },
    { name: "Pentagon", shape: MaterialShape.Pentagon },
    { name: "Gem", shape: MaterialShape.Gem },
    { name: "Sunny", shape: MaterialShape.Sunny },
    { name: "VerySunny", shape: MaterialShape.VerySunny },
    { name: "Cookie4Sided", shape: MaterialShape.Cookie4Sided },
    { name: "Cookie6Sided", shape: MaterialShape.Cookie6Sided },
    { name: "Cookie7Sided", shape: MaterialShape.Cookie7Sided },
    { name: "Cookie9Sided", shape: MaterialShape.Cookie9Sided },
    { name: "Cookie12Sided", shape: MaterialShape.Cookie12Sided },
    { name: "Ghostish", shape: MaterialShape.Ghostish },
    { name: "Clover4Leaf", shape: MaterialShape.Clover4Leaf },
    { name: "Clover8Leaf", shape: MaterialShape.Clover8Leaf },
    { name: "Burst", shape: MaterialShape.Burst },
    { name: "SoftBurst", shape: MaterialShape.SoftBurst },
    { name: "Boom", shape: MaterialShape.Boom },
    { name: "SoftBoom", shape: MaterialShape.SoftBoom },
    { name: "Flower", shape: MaterialShape.Flower },
    { name: "Puffy", shape: MaterialShape.Puffy },
    { name: "PuffyDiamond", shape: MaterialShape.PuffyDiamond },
    { name: "PixelCircle", shape: MaterialShape.PixelCircle },
    { name: "PixelTriangle", shape: MaterialShape.PixelTriangle },
    { name: "Bun", shape: MaterialShape.Bun },
    { name: "Heart", shape: MaterialShape.Heart }

]
                        delegate: Button {
                            width: 145
                            height: 48
                            
                            onClicked: {
                                mainShape.shape = modelData.shape
                            }

                            background: Rectangle {
                                width: 145
                                height: 48
                                color: mainShape.shape === modelData.shape 
                                    ? Colors.md3.primary_container
                                    : Colors.md3.surface_container_high
                                radius: mainShape.shape === modelData.shape ? 16 :8
                            }

                            contentItem: Row {
                                anchors.centerIn: parent
                                spacing: 8
                                
                                // Fixed explicit size for the preview shape icon inside the button             
                                Item {
                                    height: 10
                                    width: 5
                                }
                                MaterialShape {
                                    width: 20
                                    height: 20
                                    anchors.verticalCenter: parent.verticalCenter
                                    shape: modelData.shape
                                    color: mainShape.shape === modelData.shape 
                                        ? Colors.md3.primary 
                                        : Colors.md3.surface_container_highest
                                }
                                Item {
                                    height: 10
                                    width: 5
                                }
                                Text {
                                    text: modelData.name
                                    color: mainShape.shape === modelData.shape 
                                        ? Colors.md3.primary 
                                        : Colors.md3.surface_container_highest

                                    font.pixelSize: 12
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                            }
                        }
                    }
                }
            }
        }
}
