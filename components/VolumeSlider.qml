import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Services.Pipewire
import "../Colors.qml"

Item {
    id: root

    property real value: 0

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    Slider {
        id: slider

        anchors.fill: parent

        from: 0
        to: 1
        value: Pipewire.defaultAudioSink
               ? Pipewire.defaultAudioSink.audio.volume
               : 0

        onMoved: {
            if (Pipewire.defaultAudioSink)
                Pipewire.defaultAudioSink.audio.volume = value
        }

        background: Rectangle {
            x: slider.leftPadding
            y: slider.topPadding + slider.availableHeight / 2 - height / 2

            width: slider.availableWidth
            height:6 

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
               slider.visualPosition * (slider.availableWidth - width)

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
