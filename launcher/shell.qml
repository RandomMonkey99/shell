
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import M3Shapes
import "./components/"
import "Colors.qml"

PanelWindow {
    id: root

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "launcher"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    focusable: true
    color: "transparent"

    property string query: ""
    property string wallpaperPath: ""

    // MPRIS
    property var mediaPlayer: Mpris.players.values.length > 0
        ? Mpris.players.values[0]
        : null

    property real playerPosition: mediaPlayer
        ? mediaPlayer.position
        : 0

    property real playerLength: mediaPlayer
        ? mediaPlayer.length
        : 0

    property bool isPlaying: mediaPlayer
        ? mediaPlayer.isPlaying
        : false

    property string trackTitle: mediaPlayer
        ? (mediaPlayer.trackTitle || "Unknown title")
        : "No media playing"

    property string trackArtist: mediaPlayer
        ? (mediaPlayer.trackArtist || "")
        : ""

    property string artUrl: mediaPlayer
        ? (mediaPlayer.trackArtUrl || "")
        : ""

    readonly property int maxCardHeight: 660
    readonly property int searchHeight: 56
    readonly property int cardMargins: 48
    readonly property int layoutSpacing: 16
    readonly property int delegateHeight: 46
    readonly property int delegateSpacing: 4

    readonly property int desiredListHeight:
        filtered.values.length === 0
        ? delegateHeight
        : filtered.values.length * delegateHeight
            + (filtered.values.length - 1) * delegateSpacing

    function launchSelected() {
        const entry = results.currentItem?.modelData

        if (!entry)
            return

        entry.execute()
        Qt.quit()
    }

    function updatePlayerPosition() {
        if (mediaPlayer)
            playerPosition = mediaPlayer.position
        else
            playerPosition = 0
    }

    ScriptModel {
        id: filtered

        values: {
            const entries = [...DesktopEntries.applications.values]
            const q = root.query.trim().toLowerCase()

            if (q === "")
                return entries

            return entries.filter(entry =>
                (entry.name || "").toLowerCase().includes(q) ||
                (entry.comment || "").toLowerCase().includes(q) ||
                (entry.genericName || "").toLowerCase().includes(q)
            )
        }
    }

    // Wallpaper query: run once when the launcher opens.
    Process {
        id: wallpaperProcess

        command: [
            "sh",
            "-c",
            "awww query --json | jq -r '.[].[] | .displaying.image'"
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const path = this.text.trim()

                if (path !== "" && path !== "null")
                    root.wallpaperPath = path
            }
        }
    }

    // Only update the playback position while music is playing.
    Timer {
        interval: 500
        repeat: true
        running: root.mediaPlayer !== null && root.isPlaying

        onTriggered: root.updatePlayerPosition()
    }

    Connections {
        target: root.mediaPlayer

        function onPositionChanged() {
            root.updatePlayerPosition()
        }

        function onTrackChanged() {
            root.updatePlayerPosition()
        }
    }

    // Click outside closes the launcher.
    MouseArea {
        anchors.fill: parent
        onClicked: Qt.quit()
    }

    // Main card
    Rectangle {
        id: card

        width: Math.min(1200, root.width - 32)

        height: Math.min(
            root.maxCardHeight,
            Math.max(
                420,
                root.cardMargins
                    + root.searchHeight
                    + root.layoutSpacing
                    + root.desiredListHeight
            )
        )

        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }

        radius: 28
        bottomLeftRadius: 0
        bottomRightRadius: 0

        color: Colors.md3.surface_container

        Behavior on height {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: mouse.accepted = true
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 20

            // =====================================
            // APPLICATION LAUNCHER
            // =====================================

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16

                ClippingRectangle {
                    id: listClip

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: root.delegateHeight

                    color: "transparent"
                    radius: 16

                    Text {
                        anchors.centerIn: parent
                        visible: filtered.values.length === 0
                        text: "Nothing found"

                        color: Colors.md3.on_surface_variant
                        font.pixelSize: 14
                        font.weight: Font.Medium
                    }

                    ListView {
                        id: results

                        anchors.fill: parent
                        visible: count > 0
                        clip: true
                        spacing: root.delegateSpacing

                        model: filtered.values
                        currentIndex: filtered.values.length > 0 ? 0 : -1

                        boundsBehavior: Flickable.StopAtBounds
                        maximumFlickVelocity: 2000
                        flickDeceleration: 1200

                        delegate: Rectangle {
                            id: appDelegate

                            required property var modelData
                            required property int index

                            width: results.width
                            height: root.delegateHeight

                            radius: ListView.isCurrentItem ? 32 : 8

                            color: ListView.isCurrentItem
                                ? Colors.md3.secondary_container
                                : Colors.md3.surface_container_highest

                            topLeftRadius: index === 0 ? 32 :
                                ListView.isCurrentItem ? 32 : 8

                            topRightRadius: index === 0 ? 32 :
                                ListView.isCurrentItem ? 32 : 8

                            bottomLeftRadius:
                                index === ListView.view.count - 1 ? 32 :
                                ListView.isCurrentItem ? 32 : 8

                            bottomRightRadius:
                                index === ListView.view.count - 1 ? 32 :
                                ListView.isCurrentItem ? 32 : 8

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 14

                                Item {
                                    Layout.preferredWidth: 32
                                    Layout.preferredHeight: 32

                                    IconImage {
                                        id: appIcon

                                        anchors.fill: parent
                                        implicitSize: 32

                                        source: appDelegate.modelData.icon
                                            ? Quickshell.iconPath(
                                                appDelegate.modelData.icon,
                                                true
                                            )
                                            : ""

                                        visible: source !== ""
                                            && status === Image.Ready
                                    }

                                    Item {
                                        anchors.fill: parent
                                        visible: !appIcon.visible

                                        Grid {
                                            anchors.centerIn: parent
                                            columns: 2
                                            spacing: 3

                                            Repeater {
                                                model: 4

                                                Rectangle {
                                                    required property int index

                                                    rotation: index === 1 ? 45 : 0
                                                    width: 9
                                                    height: 9
                                                    radius: 2
                                                    color: Colors.md3.primary
                                                }
                                            }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3

                                    Text {
                                        Layout.fillWidth: true

                                        text: appDelegate.modelData.name
                                            || "Unnamed application"

                                        color: Colors.md3.on_surface
                                        font.pixelSize: 15
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            HoverHandler {
                                onHoveredChanged: {
                                    if (hovered)
                                        results.currentIndex = appDelegate.index
                                }
                            }

                            MouseArea {
                                anchors.fill: parent

                                onClicked: {
                                    results.currentIndex = appDelegate.index
                                    root.launchSelected()
                                }
                            }
                        }
                    }
                }

                // Search
                TextField {
                    id: search

                    Layout.fillWidth: true
                    Layout.preferredHeight: root.searchHeight

                    placeholderText: "Search applications"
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
                        radius: 12

                        color: search.activeFocus
                            ? Colors.md3.surface_container_highest
                            : Colors.md3.surface_container_high

                        border.width: search.activeFocus ? 2 : 1

                        border.color: search.activeFocus
                            ? Colors.md3.primary
                            : Colors.md3.outline_variant
                    }

                    onTextChanged: {
                        root.query = text
                        results.currentIndex =
                            filtered.values.length > 0 ? 0 : -1
                    }

                    Keys.onEscapePressed: event => {
                        Qt.quit()
                        event.accepted = true
                    }

                    Keys.onDownPressed: event => {
                        if (results.count > 0)
                            results.currentIndex =
                                (results.currentIndex + 1) % results.count

                        event.accepted = true
                    }

                    Keys.onUpPressed: event => {
                        if (results.count > 0)
                            results.currentIndex =
                                (results.currentIndex - 1 + results.count)
                                % results.count

                        event.accepted = true
                    }

                    Keys.onReturnPressed: event => {
                        root.launchSelected()
                        event.accepted = true
                    }

                    Keys.onEnterPressed: event => {
                        root.launchSelected()
                        event.accepted = true
                    }
                }
            }

            // Separator
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                color: Colors.md3.outline_variant
            }

            // =====================================
            // RIGHT PANEL
            // PLAYER + WALLPAPER + POWER
            // =====================================

            ColumnLayout {
                id: systemPanel

                Layout.fillHeight: true
                Layout.preferredWidth: 300
                Layout.minimumWidth: 260
                Layout.maximumWidth: 340

                spacing: 14

                // Header
                RowLayout {
                    Layout.fillWidth: true

                    ColumnLayout {
                        spacing: 2

                        Text {
                            text: "Control center"
                            color: Colors.md3.on_surface
                            font.pixelSize: 19
                            font.weight: Font.DemiBold
                        }

                        Text {
                            text: "Now playing"
                            color: Colors.md3.on_surface_variant
                            font.pixelSize: 11
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "󰣇"
                        color: Colors.md3.primary
                        font.pixelSize: 22
                    }
                }

                // =================================
                // MEDIA PLAYER
                // =================================

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 190

                    radius: 20
                    color: Colors.md3.surface_container_high

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        Row {
                            width: parent.width
                            height: 76
                            spacing: 12

                            // Album art with original M3 shape.
                            Item {
                                width: 76
                                height: 76

                                Image {
                                    id: albumArt

                                    anchors.fill: parent
                                    source: root.artUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    visible: false
                                }

                                OpacityMask {
                                    anchors.fill: albumArt
                                    source: albumArt

                                    maskSource: MaterialShape {
                                        width: 76
                                        height: 76
                                        shape: MaterialShape.Sunny
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !root.artUrl
                                    text: "󰎆"
                                    color: Colors.md3.primary
                                    font.pixelSize: 30
                                }
                            }

                            Column {
                                width: parent.width - 88
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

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

                        // Original animated wavy progress component.
                        Progress {
                            width: parent.width

                            progress: root.playerLength > 0
                                ? Math.max(
                                    0,
                                    Math.min(
                                        1,
                                        root.playerPosition / root.playerLength
                                    )
                                )
                                : 0

                            moving: root.isPlaying
                        }

                        // Original player buttons and SVG icons.
                        Row {
                            spacing: 5
                            anchors.horizontalCenter: parent.horizontalCenter

                            // Previous
                            Rectangle {
                                width: 30
                                height: 24

                                radius: rewindHover.hovered ? 16 : 4
                                topLeftRadius: 16
                                bottomLeftRadius: 16

                                anchors.verticalCenter: parent.verticalCenter

                                color: Colors.md3.secondary_container

                                HoverHandler {
                                    id: rewindHover
                                }

                                Behavior on radius {
                                    NumberAnimation { duration: 150 }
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
                                        if (root.mediaPlayer &&
                                            root.mediaPlayer.canGoPrevious)
                                            root.mediaPlayer.previous()
                                    }
                                }
                            }

                            // Play / Pause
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
                                    NumberAnimation { duration: 150 }
                                }

                                Image {
                                    id: playIcon

                                    anchors.centerIn: parent
                                    source: root.isPlaying
                                        ? "./icons/pause.svg"
                                        : "./icons/play.svg"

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
                                        if (root.mediaPlayer &&
                                            root.mediaPlayer.canTogglePlaying)
                                            root.mediaPlayer.togglePlaying()
                                    }
                                }
                            }

                            // Next
                            Rectangle {
                                width: 30
                                height: 24

                                radius: forwardHover.hovered ? 16 : 4
                                topRightRadius: 16
                                bottomRightRadius: 16

                                anchors.verticalCenter: parent.verticalCenter

                                color: Colors.md3.secondary_container

                                HoverHandler {
                                    id: forwardHover
                                }

                                Behavior on radius {
                                    NumberAnimation { duration: 150 }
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
                                        if (root.mediaPlayer &&
                                            root.mediaPlayer.canGoNext)
                                            root.mediaPlayer.next()
                                    }
                                }
                            }
                        }
                    }
                }

                // =================================
                // WALLPAPER PREVIEW
                // =================================

                ClippingRectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 130

                    radius: 18
                    color: Colors.md3.surface_container_highest

                    Image {
                        anchors.fill: parent

                        source: root.wallpaperPath
                        fillMode: Image.PreserveAspectCrop

                        asynchronous: true
                        cache: true
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom

                        height: 42

                        gradient: Gradient {
                            GradientStop {
                                position: 0
                                color: "transparent"
                            }

                            GradientStop {
                                position: 1
                                color: "#cc000000"
                            }
                        }
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: 12

                        width: parent.width - 24

                        text: root.wallpaperPath !== ""
                            ? root.wallpaperPath.split("/").pop()
                            : "No wallpaper selected"

                        color: "#ffffff"
                        font.pixelSize: 11
                        elide: Text.ElideMiddle
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.wallpaperPath === ""

                        text: "󰸉"
                        color: Colors.md3.primary
                        font.pixelSize: 32
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                // =================================
                // POWER BUTTONS — ORIGINAL ICONS
                // =================================

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Lock
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46

                        radius: lockHover.hovered ? 18 : 12
                        color: Colors.md3.secondary_container

                        Behavior on radius {
                            NumberAnimation { duration: 150 }
                        }

                        HoverHandler {
                            id: lockHover
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰌾"
                            color: Colors.md3.primary
                            font.pixelSize: 22
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: Quickshell.execDetached([
                                "qs", "-c", "lockscreen"
                            ])
                        }
                    }

                    // Reboot
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46

                        radius: rebootHover.hovered ? 18 : 12
                        color: Colors.md3.secondary_container

                        Behavior on radius {
                            NumberAnimation { duration: 150 }
                        }

                        HoverHandler {
                            id: rebootHover
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰜉"
                            color: Colors.md3.primary
                            font.pixelSize: 22
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: Quickshell.execDetached([
                                "reboot"
                            ])
                        }
                    }

                    // Power off
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46

                        radius: powerHover.hovered ? 18 : 12
                        color: Colors.md3.secondary_container

                        Behavior on radius {
                            NumberAnimation { duration: 150 }
                        }

                        HoverHandler {
                            id: powerHover
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰐥"
                            color: Colors.md3.primary
                            font.pixelSize: 22
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: Quickshell.execDetached([
                                "shutdown", "now"
                            ])
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        search.forceActiveFocus()
        wallpaperProcess.running = true
        updatePlayerPosition()
    }
}

