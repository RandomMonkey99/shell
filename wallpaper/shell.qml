import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import Qt.labs.folderlistmodel
import "./shapes"
import "Colors.qml"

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

    readonly property string colorCacheDir:
        root.wallpaperDir + "/.color-cache"

    readonly property string thumbCacheDir:
        root.wallpaperDir + "/.thumb-cache"

    readonly property string scriptPath:
        Quickshell.env("HOME") + "/.config/quickshell/wallpaper/commands.sh"

    property bool colorMode: false
    property string currentWallpaper: ""
    property string previousWallpaper: ""
    property string activeColorName: ""
    property string previousColorName: ""

    readonly property var presetThemes: [
        { name: "Red",         color: "#F44336", surface: "#2B1212" },
        { name: "Pink",        color: "#E91E63", surface: "#2B121D" },
        { name: "Purple",      color: "#9C27B0", surface: "#231229" },
        { name: "Deep Purple", color: "#673AB7", surface: "#1B142B" },
        { name: "Indigo",      color: "#3F51B5", surface: "#14182B" },
        { name: "Blue",        color: "#2196F3", surface: "#11202E" },
        { name: "Light Blue",  color: "#03A9F4", surface: "#0F242E" },
        { name: "Cyan",        color: "#00BCD4", surface: "#0E2629" },
        { name: "Teal",        color: "#009688", surface: "#0E2623" },
        { name: "Green",       color: "#4CAF50", surface: "#122614" },
        { name: "Light Green", color: "#8BC34A", surface: "#1B2612" },
        { name: "Lime",        color: "#CDDC39", surface: "#242612" },
        { name: "Yellow",      color: "#FFEB3B", surface: "#292610" },
        { name: "Amber",       color: "#FFC107", surface: "#29200E" },
        { name: "Orange",      color: "#FF9800", surface: "#291C0E" },
        { name: "Deep Orange", color: "#FF5722", surface: "#29140E" },
        { name: "Brown",       color: "#795548", surface: "#211815" },
        { name: "Blue Grey",   color: "#607D8B", surface: "#182024" },
        { name: "Grey",        color: "#9E9E9E", surface: "#1E1E1E" }
    ]

    function wrapIndex(idx, count) {
        if (count <= 0)
            return -1
        return ((idx % count) + count) % count
    }

    function toLocalPath(rawPath) {
        if (!rawPath)
            return ""
        return decodeURIComponent(String(rawPath).replace(/^file:\/\//, ""))
    }

    function rollbackOptimisticState() {
        if (root.previousWallpaper !== "") {
            root.currentWallpaper = root.previousWallpaper
            root.previousWallpaper = ""
        }
        root.activeColorName = root.previousColorName
        root.previousColorName = ""
    }

    function commitOptimisticState() {
        root.previousWallpaper = ""
        root.previousColorName = ""
    }

    Process {
        id: queryAwwProcess
        running: true
        command: ["awww", "query"]

        stdout: StdioCollector {
            onStreamFinished: {
                const match = text.match(/image:\s*(.+)/)
                if (match && match[1]) {
                    root.currentWallpaper = match[1].trim()
                }
            }
        }
    }

    Process {
        id: hideWindowsProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim()
                if (out.length > 0)
                    console.log("hide windows stdout:", out)
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const err = text.trim()
                if (err.length > 0)
                    console.error("hide windows stderr:", err)
            }
        }
    }

    Process {
        id: applyProcess

        stdout: StdioCollector {
            onStreamFinished: console.log("stdout:", text)
        }

        stderr: StdioCollector {
            onStreamFinished: console.error("stderr:", text)
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                root.commitOptimisticState()
            } else {
                root.rollbackOptimisticState()
                console.error("Wallpaper application failed with code:", exitCode)
            }
        }
    }

    Process {
        id: removeProcess

        stdout: StdioCollector {
            onStreamFinished: console.log("remove stdout:", text)
        }

        stderr: StdioCollector {
            onStreamFinished: console.error("remove stderr:", text)
        }
    }

    Process {
        id: themeProcess

        stdout: StdioCollector {
            onStreamFinished: console.log("theme stdout:", text)
        }

        stderr: StdioCollector {
            onStreamFinished: console.error("theme stderr:", text)
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                root.commitOptimisticState()
            } else {
                root.rollbackOptimisticState()
                console.error("Theme application failed with code:", exitCode)
            }
        }
    }

    function hideActiveWorkspaceWindows() {
        hideWindowsProcess.running = false
        hideWindowsProcess.command = [
            "hyprctl",
            "dispatch",
            "hl.dsp.movetoworkspacesilent({workspace=\"special:wallpaperhide\",silent=true})"
        ]
        hideWindowsProcess.running = true
    }

    function applyWallpaper(imagePath) {
        if (!imagePath || applyProcess.running)
            return

        root.previousWallpaper = root.currentWallpaper
        root.previousColorName = root.activeColorName
        root.currentWallpaper = imagePath
        root.activeColorName = ""

        hideActiveWorkspaceWindows()

        applyProcess.command = [
            "bash",
            root.scriptPath,
            imagePath
        ]
        applyProcess.running = true
    }

    function applyColorTheme(theme) {
        if (!theme || themeProcess.running)
            return

        const hexClean = theme.surface.replace(/^#/, "")
        const solidImgPath = root.colorCacheDir + "/surface_" + hexClean + ".png"

        root.previousWallpaper = root.currentWallpaper
        root.previousColorName = root.activeColorName
        root.currentWallpaper = solidImgPath
        root.activeColorName = theme.name

        hideActiveWorkspaceWindows()

        themeProcess.command = [
            "bash",
            "-c",
            "mkdir -p \"$1\" && " +
            "if [ ! -f \"$2\" ]; then " +
            "  if command -v magick >/dev/null 2>&1; then " +
            "    magick -size 1920x1080 \"xc:$3\" \"$2\"; " +
            "  elif command -v ffmpeg >/dev/null 2>&1; then " +
            "    ffmpeg -y -f lavfi -i \"color=c=$3:s=1920x1080\" -frames:v 1 \"$2\" >/dev/null 2>&1; " +
            "  fi; " +
            "fi && " +
            "awww img \"$2\" & " +
            "matugen color hex \"$4\" -m dark & " +
            "wait",
            "bash",
            root.colorCacheDir,
            solidImgPath,
            theme.surface,
            theme.color
        ]
        themeProcess.running = true
    }

    function applyItemAt(virtualIndex) {
        const count = carousel.baseCount
        if (count <= 0 || virtualIndex < 0)
            return

        const idx = root.wrapIndex(virtualIndex, count)

        if (root.colorMode) {
            root.applyColorTheme(root.presetThemes[idx])
        } else {
            const imagePath = root.toLocalPath(wallpapers.get(idx, "filePath"))
            root.applyWallpaper(imagePath)
        }
    }

    function removeWallpaper(rawFilePath, fileName) {
        const localFile = root.toLocalPath(rawFilePath)
        if (!localFile || removeProcess.running)
            return

        const thumbPath = root.thumbCacheDir + "/" + fileName + ".jpg"

        if (root.currentWallpaper === localFile || root.currentWallpaper.endsWith("/" + fileName)) {
            root.currentWallpaper = ""
        }

        removeProcess.command = ["rm", "-f", localFile, thumbPath]
        removeProcess.running = true
    }

    function toggleCarouselMode() {
        carousel.recentering = true
        root.colorMode = !root.colorMode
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
        anchors.rightMargin: 10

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

    // Right inverted corner
    Shape {
        id: rightcorner
        width: 30
        height: 30

        anchors.left: parent.left
        anchors.bottom: panel.top
        anchors.leftMargin: 10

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

    Rectangle {
        id: panel

        anchors.fill: parent
        anchors.topMargin: 50
        radius: 0
        bottomLeftRadius: 0
        bottomRightRadius: 0
        color: Colors.md3.surface_container
        clip: true

        // Search / Launcher Button
        Rectangle {
            id: searchButton
            width: 70
            height: 70
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 28
            anchors.bottomMargin: 24
            z: 10
            radius: 16
            color: Colors.md3.primary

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

        // Mode Toggle Button (Color Palette <-> Wallpaper)
        Rectangle {
            id: modeToggleButton
            width: 70
            height: 70
            anchors.right: searchButton.left
            anchors.bottom: searchButton.bottom
            anchors.rightMargin: 12
            z: 10
            radius: 16
            color: root.colorMode ? Colors.md3.secondary_container : Colors.md3.primary_container

            Text {
                text: root.colorMode ? "" : ""
                anchors.centerIn: parent
                font.pixelSize: 24
                color: root.colorMode ? Colors.md3.on_secondary_container : Colors.md3.on_primary_container
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.toggleCarouselMode()
            }
        }

        ListView {
            id: carousel

            anchors.fill: parent
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            orientation: ListView.Horizontal

            readonly property int baseCount: root.colorMode
                ? root.presetThemes.length
                : wallpapers.count

            model: baseCount > 0
                ? (baseCount > 1 ? baseCount * 5 : 1)
                : 0

            currentIndex: -1

            spacing: 1
            clip: true
            interactive: true

            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: width * 0.32
            preferredHighlightEnd: width * 0.68

            highlightFollowsCurrentItem: true
            highlightMoveVelocity: 1400
            highlightMoveDuration: -1

            snapMode: ListView.SnapToItem
            boundsBehavior: Flickable.StopAtBounds

            maximumFlickVelocity: 2600
            flickDeceleration: 2400

            property bool recentering: false

            function jumpToIndexInstant(targetIdx) {
                if (targetIdx < 0 || targetIdx >= count)
                    return

                recentering = true
                const prevBehavior = highlightMoveDuration
                highlightMoveDuration = 0
                positionViewAtIndex(targetIdx, ListView.Center)
                currentIndex = targetIdx
                highlightMoveDuration = prevBehavior
                recentering = false
            }

            function resetCenter() {
                if (baseCount > 1) {
                    const target = baseCount * 2
                    Qt.callLater(() => jumpToIndexInstant(target))
                } else if (baseCount > 0) {
                    Qt.callLater(() => jumpToIndexInstant(0))
                } else {
                    currentIndex = -1
                    recentering = false
                }
            }

            Component.onCompleted: resetCenter()
            onBaseCountChanged: resetCenter()

            function recenterIfNeeded() {
                if (baseCount < 2 || recentering)
                    return

                const count = baseCount

                if (currentIndex < count) {
                    jumpToIndexInstant(currentIndex + count * 2)
                } else if (currentIndex >= count * 4) {
                    jumpToIndexInstant(currentIndex - count * 2)
                }
            }

            onCurrentIndexChanged: recenterIfNeeded()

            delegate: Item {
                id: delegateRoot

                required property int index

                readonly property int itemCount: carousel.baseCount
                readonly property int itemIndex: root.wrapIndex(index, itemCount)

                readonly property var themeItem: (root.colorMode && itemIndex >= 0)
                    ? root.presetThemes[itemIndex]
                    : null

                readonly property string fileName: (!root.colorMode && itemIndex >= 0)
                    ? wallpapers.get(itemIndex, "fileName")
                    : ""

                readonly property string filePath: (!root.colorMode && itemIndex >= 0)
                    ? root.toLocalPath(wallpapers.get(itemIndex, "filePath"))
                    : ""

                readonly property bool isActive: {
                    if (root.colorMode) {
                        return root.activeColorName !== "" &&
                            themeItem !== null &&
                            root.activeColorName === themeItem.name
                    }
                    return root.currentWallpaper !== "" && (
                        root.currentWallpaper === filePath ||
                        root.currentWallpaper.endsWith("/" + fileName)
                    )
                }

                readonly property int distance:
                    Math.abs(index - carousel.currentIndex)

                width: distance === 0
                    ? carousel.width * 0.36
                    : carousel.width * 0.10

                height: carousel.height

                Behavior on width {
                    NumberAnimation {
                        duration: 240
                        easing.type: Easing.OutCubic
                    }
                }

                MouseArea {
                    id: selectArea
                    anchors.fill: parent
                    z: 1

                    onClicked: {
                        carousel.currentIndex = index
                        root.applyItemAt(index)
                    }
                }

                Rectangle {
                    id: imageFrame

                    anchors.fill: parent
                    anchors.margins: 4
                    z: 2
                    radius: 28
                    color: root.colorMode && delegateRoot.themeItem
                        ? delegateRoot.themeItem.surface
                        : Colors.md3.surface_container_highest
                    clip: true

                    ClippingWrapperRectangle {
                        anchors.fill: parent
                        radius: 28
                        visible: !root.colorMode

                        Image {
                            anchors.fill: parent
                            source: "file://" + root.thumbCacheDir + "/" + delegateRoot.fileName + ".jpg"
                            sourceSize.width: 640
                            sourceSize.height: 360
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 10
                        visible: root.colorMode && delegateRoot.themeItem !== null

                        Rectangle {
                            width: 48
                            height: 48
                            radius: 24
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: delegateRoot.themeItem ? delegateRoot.themeItem.color : Colors.md3.primary
                            border.width: 2
                            border.color: Colors.md3.on_surface
                        }

                        Text {
                            text: delegateRoot.themeItem ? delegateRoot.themeItem.name : ""
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: Colors.md3.on_surface
                            font.pixelSize: 15
                            font.bold: true
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: "transparent"
                        border.width: delegateRoot.isActive ? 3 : 0
                        border.color: Colors.md3.primary
                        visible: delegateRoot.isActive
                    }

                    Rectangle {
                        id: removeButton
                        width: 26
                        height: 26
                        radius: 13
                        z: 20
                        visible: !root.colorMode
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: 12
                        color: Colors.md3.error_container

                        Text {
                            anchors.centerIn: parent
                            text: "−"
                            color: Colors.md3.on_error_container
                            font.pixelSize: 16
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            z: 21
                            onClicked: {
                                root.removeWallpaper(delegateRoot.filePath, delegateRoot.fileName)
                            }
                        }
                    }

                    Rectangle {
                        id: md3Badge
                        width: 28
                        height: 28
                        radius: 14
                        z: 10
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 12
                        color: Colors.md3.primary
                        visible: delegateRoot.isActive
                        scale: delegateRoot.isActive ? 1.0 : 0.7

                        Behavior on scale {
                            NumberAnimation {
                                duration: 160
                                easing.type: Easing.OutBack
                            }
                        }

                        Canvas {
                            anchors.fill: parent
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()
                                ctx.strokeStyle = Colors.md3.on_primary
                                ctx.lineWidth = 2.4
                                ctx.lineCap = "round"
                                ctx.lineJoin = "round"
                                ctx.beginPath()
                                ctx.moveTo(8.2, 14.4)
                                ctx.lineTo(12.3, 18.5)
                                ctx.lineTo(20.0, 9.8)
                                ctx.stroke()
                            }
                        }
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
            if (carousel.baseCount > 1)
                carousel.currentIndex--
            event.accepted = true
        }

        Keys.onRightPressed: event => {
            if (carousel.baseCount > 1)
                carousel.currentIndex++
            event.accepted = true
        }

        Keys.onReturnPressed: event => {
            root.applyItemAt(carousel.currentIndex)
            event.accepted = true
        }

        Keys.onEnterPressed: event => {
            root.applyItemAt(carousel.currentIndex)
            event.accepted = true
        }

        Keys.onEscapePressed: event => {
            Qt.quit()
            event.accepted = true
        }

        Component.onCompleted: forceActiveFocus()
    }
}
