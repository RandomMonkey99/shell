
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import Qt.labs.folderlistmodel
import "./shapes"
import Quickshell.Wayland
import "Colors.qml"
import Quickshell.Widgets
import QtQuick.Shapes

PanelWindow {
    id: root

    WlrLayershell.namespace: "wallpaperswitcher"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    anchors {
        bottom: true
        left: true
        right: true
    }

    margins {
        bottom: 0
    }

    focusable: true
    color: "transparent"
    implicitHeight: 310

    readonly property string wallpaperDir:
        Quickshell.env("HOME") + "/.config/wallpaper"

    readonly property string scriptPath:
        Quickshell.env("HOME") + "/.config/quickshell/wallpaper/commands.sh"

    
    Process {
        id: applyProcess

        stdout: StdioCollector {
            onStreamFinished: console.log("stdout:", text)
        }

        stderr: StdioCollector {
            onStreamFinished: console.error("stderr:", text)
        }

        onExited: (exitCode, exitStatus) => {
            console.log("Wallpaper script exited:", exitCode)

            if (exitCode === 0) {
                root.visible = false
            } else {
                console.error("Wallpaper application failed")
            }
        }
    }

    
    function applySelection() {
        if (applyProcess.running)
            return

        if (wallpapers.count === 0 || carousel.currentIndex < 0)
            return

        const wallpaperIndex = carousel.currentIndex % wallpapers.count
        const imagePath = wallpapers.get(wallpaperIndex, "filePath")

        if (!imagePath)
            return

        console.log("Selected wallpaper:", imagePath)

        applyProcess.command = [
            "bash",
            root.scriptPath,
            imagePath
        ]

        applyProcess.running = true
    }

    FolderListModel {
        id: wallpapers

        folder: "file://" + root.wallpaperDir + "/"

        nameFilters: [
            "*.png", "*.jpg", "*.jpeg", "*.webp",
            "*.bmp", "*.gif", "*.avif"
        ]

        showDirs: false
        showFiles: true
        showHidden: false
        sortField: FolderListModel.Name
    }
    
  // Left inverted corner
  Shape {
      id: leftcorner
    width: 30 
    height: 30

    anchors.right: parent.right
    anchors.bottom: panel.top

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
            x:leftcorner.width
            y: leftcorner.width
        }

        PathLine {
            x: leftcorner.width
            y: 0
        }
    }
}

// Right inverted corner
Shape {
    id: rightcorner
    width: 30
    height: 30

    anchors.left: parent.left
    anchors.bottom: panel.top

    ShapePath {
        strokeWidth: 0
        fillColor: Colors.md3.surface_container

        startX: 0
        startY: 0

        PathArc {
            x:rightcorner.width
            y: rightcorner.width
            radiusX:rightcorner.width
            radiusY:rightcorner.width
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
Rectangle {
        id: panel

        anchors.fill: parent
        anchors.topMargin: 50
        radius: 0
        bottomLeftRadius: 0
        bottomRightRadius: 0

        color: Colors.md3.surface_container
        clip: true

        Rectangle {
            width: 70
            height: 70
            color: Colors.md3.primary
            
            radius: 16
            z: 10
            x: 1500
            y: 160

            Text {
                text: ""
                anchors.centerIn: parent
                font.pixelSize: 23
                color: Colors.md3.on_primary
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    Quickshell.execDetached(["qs", "-c", "wall"])
                    Qt.quit()
                }
            }
        }

        ListView {
            id: carousel

            anchors.fill: parent
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            orientation: ListView.Horizontal

            model: wallpapers.count > 0
                ? (wallpapers.count > 1 ? wallpapers.count * 5 : 1)
                : 0

            currentIndex: wallpapers.count > 1
                ? wallpapers.count * 2
                : wallpapers.count > 0 ? 0 : -1

            spacing: 1 
            clip: true
            interactive: true

            // Center alignment
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: width * 0.32
            preferredHighlightEnd: width * 0.68

            highlightFollowsCurrentItem: true
            highlightMoveVelocity: 1000
            highlightMoveDuration: -1

            snapMode: ListView.SnapToItem
            boundsBehavior: Flickable.StopAtBounds

            // Natural scrolling physics
            maximumFlickVelocity: 2400
            flickDeceleration: 2200

            property bool recentering: false

            function recenterIfNeeded() {
                if (wallpapers.count < 2 || recentering)
                    return

                const count = wallpapers.count

                if (currentIndex < count) {
                    recentering = true
                    currentIndex += count * 2
                    recentering = false
                } else if (currentIndex >= count * 4) {
                    recentering = true
                    currentIndex -= count * 2
                    recentering = false
                }
            }

            onCurrentIndexChanged: recenterIfNeeded()

            delegate: Item {
                id: delegateRoot

                required property int index

                readonly property int wallpaperIndex:
                    index % wallpapers.count

                readonly property string fileName:
                    wallpapers.count > 0
                        ? wallpapers.get(wallpaperIndex, "fileName")
                        : ""

                readonly property int distance:
                    Math.abs(index - carousel.currentIndex)

                // Only the width changes.
                width: {
                    if (distance === 0)
                        return carousel.width * 0.36

                    if (distance === 1)
                        return carousel.width * 0.10

                    return carousel.width * 0.10
                }

                height: carousel.height

                Behavior on width {
                    NumberAnimation {
                        duration: 400
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    id: imageFrame

                    anchors.fill: parent
                    anchors.margins: 4

                    radius: 28
                    color: Colors.md3.surface_container_highest
                    clip: true

                    ClippingWrapperRectangle {
                        anchors.fill: parent
                        radius: 28

                        Image {
                            anchors.fill: parent

                            source: "file://" + root.wallpaperDir
                                + "/.thumb-cache/" + delegateRoot.fileName + ".jpg"

                            sourceSize.width: 640
                            sourceSize.height: 360

                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent

                    onClicked: {
                        if (carousel.currentIndex === index)
                            root.applySelection()
                        else
                            carousel.currentIndex = index
                    }
                }
            }
        }
    }

    Item {
        id: keyboardCapture

        anchors.fill: parent
        focus: true

        Keys.onLeftPressed: event => {
            if (wallpapers.count > 1)
                carousel.currentIndex--

            event.accepted = true
        }

        Keys.onRightPressed: event => {
            if (wallpapers.count > 1)
                carousel.currentIndex++

            event.accepted = true
        }

        Keys.onReturnPressed: event => {
            root.applySelection()
            event.accepted = true
        }

        Keys.onEnterPressed: event => {
            root.applySelection()
            event.accepted = true
        }

        Keys.onEscapePressed: event => {
            Qt.quit()
            event.accepted = true
        }

        Component.onCompleted: forceActiveFocus()
    }
}

