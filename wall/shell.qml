import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Wayland
import "Colors.qml"

PanelWindow {
    id: root

    WlrLayershell.layer: WlrLayer.overlay
    WlrLayershell.namespace: "wallpapersearch"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    focusable: true
    color: "transparent"

    // --------------------------------------------------
    // Properties
    // --------------------------------------------------

    readonly property string home: Quickshell.env("HOME")

    readonly property string wallpaperDir:
        home + "/.config/wallpaper"

    readonly property string thumbnailScript:
        home + "/.config/quickshell/wallpaper/thumbnails.sh"

    property string query: ""
    property string downloadMessage: ""

    property var wallpapers: []
    property var selectedWallpaper: null

    property int page: 1
    property int lastPage: 1

    property bool loading: false
    property bool downloading: false

    readonly property int maxCardHeight: 720
    readonly property int searchHeight: 56
    readonly property int gridSpacing: 8
    readonly property int delegateHeight: 155

    readonly property int columns:
        Math.max(1, Math.floor((card.width - 48) / 240))

    // --------------------------------------------------
    // Wallhaven search
    // --------------------------------------------------

    function searchWallpapers(append) {
        if (searchProcess.running)
            searchProcess.running = false

        if (!append) {
            page = 1
            wallpapers = []
            selectedWallpaper = null
        }

        loading = true
        downloadMessage = ""

        searchProcess.command = [
            "curl",
            "-fsSL",
            "--get",
            "https://wallhaven.cc/api/v1/search",

            "--data-urlencode",
            "q=" + query.trim(),

            "--data-urlencode",
            "categories=111",

            "--data-urlencode",
            "purity=100",

            "--data-urlencode",
            "sorting=date_added",

            "--data-urlencode",
            "order=desc",

            "--data-urlencode",
            "page=" + page
        ]

        searchProcess.running = true
    }

    function nextPage() {
        if (loading || page >= lastPage)
            return

        page++
        searchWallpapers(true)
    }

    function selectCurrent() {
        const item = wallpaperGrid.currentItem

        if (!item)
            return

        selectedWallpaper = item.modelData
    }

    // --------------------------------------------------
    // Wallpaper download
    // --------------------------------------------------

    function downloadSelected() {
        if (!selectedWallpaper || downloading)
            return

        const wallpaper = selectedWallpaper

        // Determine original image extension
        const match = wallpaper.path.match(
            /\.(png|jpe?g|webp|avif)(?:\?|$)/i
        )

        const extension = match
            ? match[1].toLowerCase()
            : "jpg"

        const filename = wallpaper.id + "." + extension

        pendingDownload.url = wallpaper.path
        pendingDownload.destination = wallpaperDir + "/" + filename

        downloading = true
        downloadMessage = "Preparing download..."

        downloadProcess.running = true
    }

    // --------------------------------------------------
    // Download information
    // --------------------------------------------------

    QtObject {
        id: pendingDownload

        property string url: ""
        property string destination: ""
    }

    // --------------------------------------------------
    // Search process
    // --------------------------------------------------

    Process {
        id: searchProcess

        stdout: StdioCollector {
            id: searchOutput
        }

        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text.trim() !== "")
                    console.log("Wallhaven:", this.text)
            }
        }

        onExited: (exitCode, exitStatus) => {
            root.loading = false

            if (exitCode !== 0) {
                console.log("Wallhaven search failed:", exitCode)
                root.downloadMessage = "Search failed"
                root.appendResults = false
                return
            }

            try {
                const response = JSON.parse(searchOutput.text)

                const results = response.data || []

                root.lastPage = response.meta.last_page || 1

                if (root.appendResults) {
                    root.wallpapers =
                        root.wallpapers.concat(results)
                } else {
                    root.wallpapers = results
                }

                root.appendResults = false

                wallpaperGrid.currentIndex =
                    root.wallpapers.length > 0 ? 0 : -1

            } catch (error) {
                console.log("Wallhaven JSON error:", error)

                root.downloadMessage = "Invalid API response"
                root.appendResults = false
            }
        }
    }

    property bool appendResults: false

    // --------------------------------------------------
    // Download process
    // --------------------------------------------------

    Process {
        id: downloadProcess

        command: [
            "bash",
            "-c",
            'mkdir -p "$1" && curl -fL --retry 2 --connect-timeout 15 --silent --show-error "$2" -o "$3"',
            "wallhaven-download",
            root.wallpaperDir,
            pendingDownload.url,
            pendingDownload.destination
        ]

        onStarted: {
            root.downloadMessage = "Downloading wallpaper..."
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.downloading = false
                root.downloadMessage = "Download failed"

                console.log("Wallpaper download failed:", exitCode)
                return
            }

            console.log(
                "Downloaded wallpaper:",
                pendingDownload.destination
            )

            root.downloadMessage = "Generating thumbnails..."

            thumbnailProcess.running = true
        }
    }

    // --------------------------------------------------
    // Thumbnail generation
    // --------------------------------------------------

    Process {
        id: thumbnailProcess

        command: [
            "bash",
            root.thumbnailScript
        ]

        onExited: (exitCode, exitStatus) => {
            root.downloading = false

            if (exitCode === 0) {
                console.log("Thumbnails generated successfully")

                root.downloadMessage = "Wallpaper saved!"

                Qt.quit()
            } else {
                root.downloadMessage =
                    "Wallpaper saved, but thumbnail generation failed"

                console.log(
                    "Thumbnail script failed:",
                    exitCode
                )
            }
        }
    }

    // --------------------------------------------------
    // Search debounce
    // --------------------------------------------------

    Timer {
        id: searchTimer

        interval: 500
        repeat: false

        onTriggered: root.searchWallpapers(false)
    }

    // --------------------------------------------------
    // Click outside to close
    // --------------------------------------------------

    MouseArea {
        anchors.fill: parent

        onClicked: Qt.quit()
    }

    // --------------------------------------------------
    // Main popup
    // --------------------------------------------------

    Rectangle {
        id: card

        width: Math.min(900, root.width - 32)

        height: Math.min(
            root.maxCardHeight,
            root.height - 40
        )

        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }

        radius: 28

        bottomLeftRadius: 0
        bottomRightRadius: 0

        color: Colors.md3.surface_container

        MouseArea {
            anchors.fill: parent

            onClicked: mouse.accepted = true
        }
        RowLayout {
            x: load.visible ? 700 : 770
                y : 570
                z: 10
                spacing: 5

                // Load more
                Rectangle {
                    id: load
                    implicitWidth: 70
                    implicitHeight: 70

                    radius: 8
                    topLeftRadius: 32
                    bottomLeftRadius: 32
                    color: Colors.md3.surface_container_highest

                    visible: root.page < root.lastPage

                    Text {
                        anchors.centerIn: parent

                        text: root.loading
                            ? "󰑐"
                            : "󰑐"

                        color: Colors.md3.on_surface

                        font.pixelSize: 32
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        anchors.fill: parent

                        enabled: !root.loading

                        onClicked: root.nextPage()
                    }
                }

                // Download
        Rectangle {
                    implicitWidth: 70
                    implicitHeight: 70
                    radius: load.visible ? 8 : 32
                    topRightRadius: 32
                    bottomRightRadius: 32

                    color: root.selectedWallpaper && !root.downloading
                        ? Colors.md3.primary
                        : Colors.md3.primary

                    Text {
                        anchors.centerIn: parent

                        text: root.downloading
                            ? "󰇚"
                            : "󰄬"

                        color: root.selectedWallpaper && !root.downloading
                            ? Colors.md3.on_primary
                            : Colors.md3.on_primary

                        font.pixelSize: 32
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        anchors.fill: parent

                        enabled:
                            root.selectedWallpaper !== null &&
                            !root.downloading

                        onClicked: root.downloadSelected()
                    }
                }
            }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24

            spacing: 16


            // --------------------------------------------------
            // Search field
            // --------------------------------------------------

            TextField {
                id: search

                Layout.fillWidth: true
                Layout.preferredHeight: root.searchHeight

                placeholderText: "Search wallpapers..."
                placeholderTextColor: Colors.md3.on_surface_variant

                text: root.query
                color: Colors.md3.on_surface

                font.pixelSize: 16

                leftPadding: 16
                rightPadding: 16

                selectByMouse: true

                verticalAlignment: TextInput.AlignVCenter

                cursorDelegate: Rectangle {
                    width: 2
                    radius: 1

                    color: Colors.md3.primary
                }

                background: Rectangle {
                    radius: 16

                    color: search.activeFocus
                        ? Colors.md3.surface_container_highest
                        : Colors.md3.surface_container_high

                    border.width: search.activeFocus ? 2 : 1

                    border.color: search.activeFocus
                        ? Colors.md3.primary
                        : Colors.md3.outline_variant

                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                        }
                    }

                    Behavior on border.color {
                        ColorAnimation {
                            duration: 150
                        }
                    }
                }

                onTextChanged: {
                    root.query = text
                    searchTimer.restart()
                }

                Keys.onEscapePressed: event => {
                    Qt.quit()
                    event.accepted = true
                }

                Keys.onDownPressed: event => {
                    if (wallpaperGrid.count > 0) {
                        wallpaperGrid.currentIndex = Math.min(
                            wallpaperGrid.currentIndex + root.columns,
                            wallpaperGrid.count - 1
                        )

                        wallpaperGrid.positionViewAtIndex(
                            wallpaperGrid.currentIndex,
                            GridView.Contain
                        )
                    }

                    event.accepted = true
                }

                Keys.onUpPressed: event => {
                    if (wallpaperGrid.count > 0) {
                        wallpaperGrid.currentIndex = Math.max(
                            wallpaperGrid.currentIndex - root.columns,
                            0
                        )

                        wallpaperGrid.positionViewAtIndex(
                            wallpaperGrid.currentIndex,
                            GridView.Contain
                        )
                    }

                    event.accepted = true
                }

                Keys.onRightPressed: event => {
                    if (wallpaperGrid.count > 0) {
                        wallpaperGrid.currentIndex = Math.min(
                            wallpaperGrid.currentIndex + 1,
                            wallpaperGrid.count - 1
                        )

                        wallpaperGrid.positionViewAtIndex(
                            wallpaperGrid.currentIndex,
                            GridView.Contain
                        )
                    }

                    event.accepted = true
                }

                Keys.onLeftPressed: event => {
                    if (wallpaperGrid.count > 0) {
                        wallpaperGrid.currentIndex = Math.max(
                            wallpaperGrid.currentIndex - 1,
                            0
                        )

                        wallpaperGrid.positionViewAtIndex(
                            wallpaperGrid.currentIndex,
                            GridView.Contain
                        )
                    }

                    event.accepted = true
                }

                Keys.onReturnPressed: event => {
                    root.selectCurrent()
                    event.accepted = true
                }

                Keys.onEnterPressed: event => {
                    root.selectCurrent()
                    event.accepted = true
                }
            }

            // --------------------------------------------------
            // Wallpaper grid
            // --------------------------------------------------

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ClippingRectangle {
                    anchors.fill: parent

                    radius: 4 
                    color: "transparent"

                    GridView {
    id: wallpaperGrid

    anchors.fill: parent

    clip: true
    interactive: true

    cellWidth: width / root.columns
    cellHeight: root.delegateHeight

    model: root.wallpapers

    currentIndex: count > 0 ? 0 : -1

    // Scrolling physics
    boundsBehavior: Flickable.StopAtBounds
    maximumFlickVelocity: 5000
    flickDeceleration: 4000

    // Rendering performance
    pixelAligned: true
    cacheBuffer: 600
    reuseItems: true

    // Smooth positioning
    snapMode: GridView.NoSnap

    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded

        width: 4

        contentItem: Rectangle {
            radius: 4
            color: Colors.md3.outline
        }

        background: Rectangle {
            color: "transparent"
        }
    }

                        delegate: Rectangle {
                            id: wallpaperDelegate

                            required property var modelData
                            required property int index

                            width: wallpaperGrid.cellWidth - root.gridSpacing
                            height: wallpaperGrid.cellHeight - root.gridSpacing

                            radius: GridView.isCurrentItem ? 16 : 4

                            color: GridView.isCurrentItem
                                ? Colors.md3.secondary_container
                                : Colors.md3.surface_container_high

                            border.width:
                                root.selectedWallpaper?.id === modelData.id
                                ? 2 : 0

                            border.color: Colors.md3.primary

                            Behavior on radius {
                                NumberAnimation {
                                    duration: 180
                                    easing.type: Easing.OutCubic
                                }
                            }

                            // Wallpaper content
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 4

                                spacing: 5

                                // Thumbnail
                                ClippingRectangle {
                                    id: thumbRect
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    radius: 4

                                    color: Colors.md3.surface_container_highest
                                    Behavior on radius {
                                        NumberAnimation {
                                            duration: 100
                                        }
                                    }
                                    Image {
    id: thumbnail

    anchors.fill: parent

    source: wallpaperDelegate.modelData.thumbs.large

    fillMode: Image.PreserveAspectCrop

    asynchronous: true
    cache: true

    // Don't animate image loading
    retainWhileLoading: false

    visible: status === Image.Ready
}
                                    // Loading placeholder
                                    Text {
                                        anchors.centerIn: parent

                                        visible:
                                            thumbnail.status === Image.Loading ||
                                            thumbnail.status === Image.Null

                                        text: "Loading..."

                                        color: Colors.md3.on_surface_variant

                                        font.pixelSize: 11
                                    }

                                    // Error placeholder
                                    Text {
                                        anchors.centerIn: parent

                                        visible:
                                            thumbnail.status === Image.Error

                                        text: "Image unavailable"

                                        color: Colors.md3.on_surface_variant

                                        font.pixelSize: 11
                                    }

                                    // Selection overlay
                                    Rectangle {
                                        anchors.fill: parent

                                        visible:
                                            root.selectedWallpaper?.id ===
                                            wallpaperDelegate.modelData.id

                                        color: "#55000000"

                                        radius: 12

                                        Rectangle {
                                            anchors.centerIn: parent
                                            color: Colors.md3.primary
                                            height: 33
                                            width: 33
                                            radius: 90
                                            Shape {
                                                anchors.centerIn: parent
                                                anchors.fill: parent
                                                ShapePath {
                                                    strokeWidth: 6
                                                    strokeColor: Colors.md3.on_primary
                                                    startX: 16; startY: 23
                                                    PathLine {
                                                        x: 10
                                                        y: 17
                                                    }
                                                    PathLine {
                                                        x: 20
                                                        y: 
                                                    }
                                                }
                                            }
                                        } 
                                    }
                                }

                            }

                            // Hover selection
                            HoverHandler {
                                onHoveredChanged: {
                                    if (hovered)
                                        wallpaperGrid.currentIndex =
                                        wallpaperDelegate.index
                                        thumbRect.radius = 16
                                        wallpaperDelegate.radius = 16
                                    if (!hovered)
                                        thumbRect.radius = 4
                                        wallpaperDelegate.radius = 4

                                }
                            }

                            // Click selection
                            MouseArea {
                                anchors.fill: parent

                                onClicked: {
                                    wallpaperGrid.currentIndex =
                                        wallpaperDelegate.index

                                    root.selectedWallpaper =
                                        wallpaperDelegate.modelData
                                }

                                onDoubleClicked: {
                                    wallpaperGrid.currentIndex =
                                        wallpaperDelegate.index

                                    root.selectedWallpaper =
                                        wallpaperDelegate.modelData

                                    root.downloadSelected()
                                }
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 150
                                }
                            }
                        }
                    }

                    // --------------------------------------------------
                    // Empty state
                    // --------------------------------------------------

                    Column {
                        anchors.centerIn: parent

                        spacing: 8

                        visible:
                            !root.loading &&
                            root.wallpapers.length === 0

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter

                            text: "No wallpapers found"

                            color: Colors.md3.on_surface

                            font.pixelSize: 16
                            font.weight: Font.Medium
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter

                            text: "Try another search"

                            color: Colors.md3.on_surface_variant

                            font.pixelSize: 12
                        }
                    }

                    // --------------------------------------------------
                    // Loading state
                    // --------------------------------------------------

                    Text {
                        anchors.centerIn: parent

                        visible:
                            root.loading &&
                            root.wallpapers.length === 0

                        text: "Searching Wallhaven..."

                        color: Colors.md3.on_surface_variant

                        font.pixelSize: 14
                    }
                }
            }

            // --------------------------------------------------
            // Bottom controls
            // --------------------------------------------------

            

            

        }
    }

    // --------------------------------------------------
    // Startup
    // --------------------------------------------------

    Component.onCompleted: {
        search.forceActiveFocus()
        searchWallpapers(false)
    }
}

