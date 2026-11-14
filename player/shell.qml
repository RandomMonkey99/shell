
import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import Quickshell.Wayland
import Qt5Compat.GraphicalEffects
import M3Shapes
PanelWindow {
    id: root

    implicitWidth: 350
    implicitHeight: 160
    anchors.right: true
    anchors.top: true
    margins {
        top: 51 
        right: 25
    }
    WlrLayershell.exclusionMode: WlrLayershell.Ignore
    visible:!(player === null)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Bottom

    property var player: Mpris.players.values[0] ?? null

    property string trackTitle: player
        ? (player.trackTitle || "Unknown title")
        : "No media playing"

    property string trackArtist: player
        ? (player.trackArtist || "")
        : ""

    property string artUrl: player
        ? (player.trackArtUrl || "")
        : ""

    property bool isPlaying: player ? player.isPlaying : false
    property real position: player ? player.position : 0
    property real length: player ? player.length : 0
    // Refresh the progress display while playback is active.
    Timer {
        interval: 500
        running: root.player !== null && root.isPlaying
        repeat: true
        onTriggered: {
            if (root.player)
                root.position = root.player.position
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Colors.md3.surface_container 
        radius: 16
        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 8
            anchors.topMargin: 25
            Row {
                spacing: 12

                Rectangle {
                    width: 64
                    height: 64
                    radius: 4 
                    color: "transparent"
                    clip: true
                    rotation: root.isPlaying ? 180 : 0 
                    Timer {
                        running: root.isPlaying 
                        repeat: true
                        interval: 400
                        onTriggered: {
                            parent.rotation = parent.rotation + 10
                        }
                    }
                    Behavior on rotation {
                        NumberAnimation {
                            duration: 400
                        }
                    }
                    Image {
                        id: albumArt
                        anchors.fill: parent
                        source: root.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: false
                    }                    
                    OpacityMask {
                        anchors.fill: albumArt
                        source: albumArt

                        maskSource: MaterialShape {
                            shape: MaterialShape.Sunny
                            width: 64
                            height: 64
                        }
                    }
                }

                Column {
                    width: 220
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Text {
                        width: parent.width
                        text: root.trackTitle
                        font.pixelSize: 15
                        font.bold: true
                        color: Colors.md3.primary
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: root.trackArtist
                        font.pixelSize: 12
                        color: Colors.md3.secondary
                        elide: Text.ElideRight
                    }
                }
            }

            Progress {
                progress: root.length > 0
                            ? Math.max(0, Math.min(1,
                                root.position / root.length))
                            : 0
                width: parent.width     
                moving: root.isPlaying
            } 

            Row {
                spacing: 5 
                anchors.horizontalCenter: parent.horizontalCenter

                Rectangle {
                    width: 30 
                    height: 24
                    radius: rewindHover.hovered ? 16 : 4
                    anchors.verticalCenter: parent.verticalCenter
                    topLeftRadius: 16
                    bottomLeftRadius: 16
                    color: Colors.md3.secondary_container
                    HoverHandler {
                        id: rewindHover
                    }
                    Behavior on radius {
                        NumberAnimation {
                            duration: 150
                        }
                    }
                    Image {
                        id: iconImage
                        anchors.centerIn: parent
                        source: "./icons/rewind.svg"
                        sourceSize: Qt.size(24, 24)
                        visible: false
                    }

                    ColorOverlay {
                        anchors.fill: iconImage
                        source: iconImage
                        color: Colors.md3.primary
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.player &&
                                root.player.canGoPrevious)
                                root.player.previous()
                        }
                    }
                }        
                    
                

                 Rectangle {
                    width: 24
                    height: 30 
                    color: Colors.md3.secondary
                    radius: playHover.hovered ? 16 : 4
                    anchors.verticalCenter: parent.verticalCenter
                    HoverHandler {
                        id: playHover
                    }
                    Behavior on radius {
                        NumberAnimation {
                            duration: 150
                        }
                    }
                    Image {
                        id: playIcon
                        anchors.centerIn: parent
                        source: root.isPlaying ? "./icons/pause.svg" : "./icons/play.svg"
                        sourceSize: Qt.size(24, 24)
                        visible: false
                    }

                    ColorOverlay {
                        anchors.fill: playIcon 
                        source: playIcon 
                        color: Colors.md3.surface_container
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.player &&
                                root.player.canTogglePlaying)
                                root.player.togglePlaying()
                        }
                    }
                }    
                
                Rectangle {
                    width: 30 
                    height: 24
                    radius: forwardHover.hovered ? 16 : 4
                    anchors.verticalCenter: parent.verticalCenter
                    topRightRadius: 16
                    bottomRightRadius: 16
                    color: Colors.md3.secondary_container
                    HoverHandler {
                        id: forwardHover 
                    }
                    Behavior on radius {
                        NumberAnimation {
                            duration: 150
                        }
                    }
                    Image {
                        id: forwardIcon
                        anchors.centerIn: parent
                        source: "./icons/forward.svg"
                        sourceSize: Qt.size(24, 24)
                        visible: false
                    }

                    ColorOverlay {
                        anchors.fill: forwardIcon
                        source: forwardIcon
                        color: Colors.md3.primary
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.player &&
                                root.player.canGoNext)
                                root.player.next()
                        }
                    }
                }        

            }
        }
    }
}

