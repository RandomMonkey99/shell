import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Controls.Fusion
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "Colors.qml"

Item {
    id: root

    property real brightness: 0.5

    Process {
        id: getBrightness

        command: ["brightnessctl", "-m"]

        stdout: StdioCollector {
            onStreamFinished: {
                const output = this.text

                const match = output.match(/,(\d+)%/)

                if (match)
                    root.brightness = Number(match[1]) / 100
            }
        }
    }

    Process {
        id: setBrightness
    }

    Component.onCompleted: {
        getBrightness.running = true
    }

    Slider {
        id: slider

        anchors.fill: parent

        from: 0
        to: 1
        value: root.brightness

        onMoved: {
            root.brightness = value

            setBrightness.command = [
                "brightnessctl",
                "set",
                Math.round(value * 100) + "%"
            ]

            setBrightness.running = true
        }

        background: Rectangle {
            x: slider.leftPadding
            y: slider.topPadding +
               slider.availableHeight / 2 -
               height / 2

            width: slider.availableWidth
            height: 6

            radius: 3
            color: Colors.md3.surface_container_highest

            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: 3
                color: Colors.md3.primary
            }
        }

        handle: Rectangle {
            x: slider.leftPadding +
               slider.visualPosition *
               (slider.availableWidth - width)

            y: slider.topPadding +
               slider.availableHeight / 2 -
               height / 2

            width: 10 
            height: 14
            
            border {
                color: Colors.md3.secondary_container
                width: 9 
            }

            color: Colors.md3.secondary_container
            Rectangle {
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    verticalCenter: parent.verticalCenter
                }
                color: Colors.md3.primary
                width:2 
                height: 12
            }
        }
    }
}
