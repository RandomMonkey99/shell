import Quickshell.Services.Mpris
import QtQuick.Layouts
import QtQuick.Controls.Fusion
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "./components/"
import "Colors.qml"
import M3Shapes
import Quickshell.Services.UPower
import Quickshell.Networking
import Qt5Compat.GraphicalEffects
import QtQuick.Shapes
import QtQuick.Controls.Material

ShellRoot {
    id: root
    // System Status Variables
    property var wifiDevice: {
        for (const device of Networking.devices.values) {
            if (device.type === DeviceType.Wifi)
                return device
        }
        return null
    }
    Material.theme: Material.Dark
    Material.accent: Material.Purple
    property var selectedWifiNetwork: null
    property bool wifiNeedsPassword: false
    property string wifiStatus: ""
    property string wifiname: {
        if (!wifiDevice)
            return "No Wi-Fi 󰤭"
        for (const network of wifiDevice.networks.values) {
            if (network.connected)
                return network.name
        }
        return ""
    }
    property string volumeText: "--%"
    property string backlightText: "--%"
    property string batteryText: "--"
    property int batteryLevel: 0
    property string batteryStatus: "--"
    property string powerprofilesStatus

    property bool trackArtHovered: false
    property bool playerPopupHovered: false

    function openPlayerPopup() {
        playerPopupCloseTimer.stop()

        if (root.mediaPlayer)
            playerPopup.visible = true
    }

    function schedulePlayerPopupClose() {
        playerPopupCloseTimer.restart()
    }

    Timer {
        id: playerPopupCloseTimer
        interval: 200
        repeat: false

        onTriggered: {
            if (!root.trackArtHovered && !root.playerPopupHovered)
                playerPopup.visible = false
        }
    }

    property var mediaPlayer: Mpris.players.values[0] ?? null

    property string trackTitle: mediaPlayer
        ? (mediaPlayer.trackTitle || "Unknown title")
        : "No media playing"

    property string trackArtist: mediaPlayer
        ? (mediaPlayer.trackArtist || "")
        : ""

    property string artUrl: mediaPlayer
        ? (mediaPlayer.trackArtUrl || "")
        : ""

    property bool isPlaying: mediaPlayer ? mediaPlayer.isPlaying : false
    property real position: mediaPlayer ? mediaPlayer.position : 0
    property real length: mediaPlayer ? mediaPlayer.length : 0

    // Colors
    // Hyprland workspace switcher
    Process {
        id: workspaceProc
        property int workspace: 1
        property string luaText: ""
        command: [ "hyprctl",  "eval", luaText ]
    }

    // Audio Process (wpctl / Pipewire)
    Process {
        id: audioProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data) {
                    let parts = data.trim().split(/\s+/)
                    if (parts.length >= 2) {
                        let vol = Math.round(parseFloat(parts[1]) * 100)
                        let isMuted = data.includes("[MUTED]")
                        root.volumeText = isMuted || vol === 0 ? "muted" : "volume"
                    }
                }
            }
        }
    }
    // Backlight Process (brightnessctl)
    Process {
        id: brightnessProc
        command: ["sh", "-c", "brightnessctl -m | cut -d',' -f5"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data && data.trim() !== "") {
                    root.backlightText = data.trim().replace("%", "") + "%"
                } 
                else {
                    root.backlightText = "N/A"
                }
            }
        }
    }

    // Battery Process
    Process {
        id: batteryProc
        command: ["sh", "-c", "cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -1"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data && data.trim() !== "") {
                    root.batteryText = data.trim()
                    root.batteryLevel = Math.max(0, Math.min(100, parseInt(data.trim(), 10) || 0))
                } else {
                    root.batteryText = "N/A"
                    root.batteryLevel = 0
                }
            }
        }
    }
     
    // Periodic Refresh Timer
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            if (!audioProc.running) audioProc.running = true
            if (!brightnessProc.running) brightnessProc.running = true
            if (!batteryProc.running) batteryProc.running = true
        }
    }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: bar
            property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Overlay
            anchors {
                top: true 
                right: true
                left: true
            }

            Behavior on margins.right {
                NumberAnimation {
                    duration: 100
                }
            }
           
            Behavior on margins.left {
                NumberAnimation {
                    duration: 100
                }
            }
            implicitHeight: 36
            color: "transparent"
            Rectangle {
                id: barBackground
                anchors.fill: parent
                color: Colors.md3.surface_container
                border.color: Colors.md3.primary_container
                border.width:0
                radius: 0
                

                // ================= LEFT SECTION =================
                Row {
                    id: leftSection
                    anchors.left: parent.left
                    anchors.leftMargin:  25
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 19

                    Rectangle { 
                        width: workspaceRow.width
                        height: workspaceRow.height
                        radius: 16
                        color: Colors.md3.secondary_container
                        Behavior on width {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Row {
                            id: workspaceRow
                            spacing: 20
                            anchors.verticalCenter: parent.verticalCenter

                            Repeater {
                                model: Hyprland.workspaces
                                
                                Item {
        id: workspaceItem

        width: workspacetext.width + 4
        height: 24

        property var workspace: Hyprland.workspaces.values.find(
            ws => ws.id === index + 1
        ) ?? null

        property bool isActive: Hyprland.focusedWorkspace.id === (index + 1)

        readonly property var roundedShapes: [
            MaterialShape.Square,
            MaterialShape.Arch,
            MaterialShape.SemiCircle,
            MaterialShape.Oval,
            MaterialShape.Triangle,
            MaterialShape.Gem,
            MaterialShape.Sunny
        ]

        function randomizeShape() {
            workspaceShape.shape =
                roundedShapes[Math.floor(Math.random() * roundedShapes.length)]
        }

        onIsActiveChanged: {
            if (isActive)
                randomizeShape()
        }

        Rectangle {
            id: workspacetext

            width: 20
            height: 20
            radius: 32
            rotation: isActive ? 0 : 180
            color: "transparent"
            anchors.centerIn: parent

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    var text = "'hl.dispatch(hl.dsp.focus({ workspace = \"%1\" }))'"
                    root.workspaceProc.workspace = index + 1
                    root.workspaceProc.luaText = text.arg(index + 1)
                    root.workspaceProc.running = true
                }
            }

            Rectangle {
                visible: !workspaceItem.isActive
                color: Colors.md3.surface_container
                width: 10
                height: 10
                radius: 16
                anchors.centerIn: parent
            }

            MaterialShape {
                id: workspaceShape

                width: 15 
                height: 15
                anchors.centerIn: parent

                color: Colors.md3.primary
                visible: workspaceItem.isActive

                shape: MaterialShape.Circle
                animationDuration: 500
                animationEasing.type: Easing.OutBounce
            }

            Behavior on rotation {
                SpringAnimation {
                    spring: 4
                    damping: 0.5
                    mass: 4
                }
            }
        }
    }
                                
                            }
                        } 
                    }
                    Rectangle {
                        width: activeWindow.width + 20
                        height: 24
                        color: Colors.md3.secondary_container
                        radius: 32
                        Text {
                            id: activeWindow
                            anchors.centerIn: parent
                            text: Hyprland.activeToplevel
                                  && Hyprland.activeToplevel.workspace.id === Hyprland.focusedWorkspace.id
                                  ? Hyprland.activeToplevel.title
                                  : "Desktop"

                            color: Colors.md3.primary
                            font.pixelSize: 14
                        }
                        Behavior on width {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                    }
                }

                // ================= CENTER SECTION =================
                  
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10
                    Rectangle {
                        height: 25 
                        width: clock.width + 20
                        radius: 16 
                        color: Colors.md3.secondary_container
                        Label {
                           anchors.centerIn: parent 
                        id: clock
                        color: Colors.md3.primary
                        font.pixelSize: 14
                        font.letterSpacing:2 
                        font.weight: Font.Bold

                        property var date: new Date()

                        Timer {
                            running: true
                            repeat: true
                            interval: 1000
                            onTriggered: clock.date = new Date()
                        }

                        text: {
                            const hours = this.date.getHours().toString().padStart(2, '0')
                            const minutes = this.date.getMinutes().toString().padStart(2, '0')
                            return `  <b>${hours} ${minutes}</b>  `
                        }

                        Behavior on rotation {
                                SpringAnimation {
                                    spring: 10 
                                    damping: 0.7 
                                    mass: 3 
                                }
                            }

                        HoverHandler {
                            id: clockhover
                        }
                        Timer {
                            id: rotateTimer
                            interval: 40
                            running: false
                            repeat: true
                            onTriggered: parent.rotation = parent.rotation + 90
                            onRunningChanged: {
                                parent.rotation = 0
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: function(mouse) {
                                rotateTimer.running = !rotateTimer.running
                            }
                        } 
                    } 
                }
                
                Image {
                    id: trackart

                    anchors.verticalCenter: parent.verticalCenter

                    width: 27
                    height: 27

                    source: root.mediaPlayer ? root.mediaPlayer.trackArtUrl : ""
                    visible: root.mediaPlayer !== null

                    fillMode: Image.PreserveAspectCrop

                    HoverHandler {
                        id: trackArtHover

                        onHoveredChanged: {
                            root.trackArtHovered = hovered

                            if (hovered)
                                root.openPlayerPopup()
                            else
                                root.schedulePlayerPopupClose()
                        }
                    }
                } 
                }
                // ================= RIGHT SECTION =================
                Row {
                    id: rightSection
                    anchors.right: parent.right
                    anchors.rightMargin: 25
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3 
                    Rectangle {
                        id: wifiContainer
                        width: wifiText.width + 24
                        height: 25
                        radius: wifiHover.hovered ? 16 : 4 
                        topLeftRadius: 16
                        bottomLeftRadius: 16
                        color: Colors.md3.secondary_container
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                id: wifiText
                                color: Colors.md3.primary
                                font.pixelSize: 14
                                text: "   " + root.wifiname + "   "
                            }

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSource: "./assets/wifi.svg"
                                iconColor: Colors.md3.primary
                                size: 16
                            }

                        }

                        TapHandler {
                            onTapped: {
                                wifiPopup.visible = !wifiPopup.visible
                                if (wifiPopup.visible && root.wifiDevice)
                                    root.wifiDevice.scannerEnabled = true
                            }
                        }
                        HoverHandler {
                            id: wifiHover
                        }
                    }
                    Rectangle {
                        width: volumeModule.width
                        height: 25
                        radius: volumeHover.hovered ? 16 : 4 
                        color: Colors.md3.secondary_container
                        Behavior on radius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Item {
                            id: volumeModule

                            width: volumeHover.hovered ? 140 : volumeText.width + 20
                            height: parent.height
                            anchors.verticalCenter: parent.verticalCenter

                            Behavior on width {
                                SpringAnimation {
                                    spring: 5
                                    damping: 0.3
                                }
                            }

                            HoverHandler {
                                id: volumeHover
                            }

                            VolumeSlider {
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.right: volumeText.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                height: 10
                                opacity: volumeHover.hovered ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation { duration: 150 }
                                }
                            }

                            Icon {
                                id: volumeText
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                iconSource: root.volumeText === "muted"
                                    ? "./assets/mute.svg"
                                    : "./assets/volume.svg"
                                iconColor: Colors.md3.primary
                                size: 16 
                            }
                        }
                    }
                    Rectangle {
                        id: backlightContainer

                        width: backlightModule.width
                        height: 25
                        radius: backlightHover.hovered ? 16 : 4
                        color: Colors.md3.secondary_container

                        Behavior on radius {
                            NumberAnimation { duration: 100 }
                        }

                        

                        Item {
                            id: backlightModule

                            width: backlightHover.hovered ? 140 : backlightIcon.width + 20 
                            height: parent.height
                            anchors.verticalCenter: parent.verticalCenter

                            HoverHandler {
                                id: backlightHover
                            }
                            Behavior on width {
                                SpringAnimation {
                                    spring: 5
                                    damping: 0.3 
                                }
                            }
                            BacklightSlider {
                                id: backlightSlider

                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.right: backlightIcon.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter

                                height: 10
                                opacity: backlightHover.hovered ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation { duration: 150 }
                                }
                            }

                            Icon {
                                id: backlightIcon
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                iconSource: "./assets/backlight.svg"
                                iconColor: Colors.md3.primary
                                size: 16
                            }
                        }
                    }
                    Rectangle {
                        id: powerprofilesContainer
                        width: visible ? 85 : 0 
                        height: 25
                        radius: 4 
                        bottomRightRadius: 16
                        topRightRadius: 16
                        color: Colors.md3.secondary_container
                        visible: false
                        Behavior on width {
                            SpringAnimation {
                                spring: 5
                                damping: 0.3 
                            }
                        }
                        Row {
                            spacing: 5
                            anchors.centerIn: parent
                            anchors.horizontalCenter: parent.horizontalCenter
                            Rectangle {
                                width: powerprofilesContainer.visible ? 20 : 0 
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#a6d394"
                                radius: powerSaverHover.hovered ? 16 : 4
                                Text {
                                    text: ""
                                    anchors.centerIn: parent
                                }
                                TapHandler {
                                    onTapped: {
                                        PowerProfiles.profile = PowerProfile.PowerSaver
                                        batteryprogress.visible = true
                                        powerprofilesContainer.visible = false
                                    }
                                }
                                HoverHandler {
                                    id: powerSaverHover
                                }
                                Behavior on radius {
                                    NumberAnimation {
                                        duration: 100
                                    }
                                }
                                Behavior on width {
                                    SpringAnimation {
                                        spring: 5
                                        damping: 0.3 
                                    }
                                }
                            }
                            Rectangle {
                                width:  powerprofilesContainer.visible ? 20 : 0 
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter
                                radius: balancedHover.hovered ? 16 :4
                                color: "#afc6ff"                            
                                Text {
                                    text: "󰗑"
                                    anchors.centerIn: parent
                                }
                                TapHandler {
                                    onTapped: {
                                        PowerProfiles.profile = PowerProfile.Balanced
                                        batteryprogress.visible = true
                                        powerprofilesContainer.visible = false
                                    }
                                }
                                HoverHandler {
                                    id: balancedHover
                                }
                                Behavior on radius {
                                    NumberAnimation {
                                        duration: 100
                                    }
                                }
                                Behavior on width {
                                    SpringAnimation {
                                        spring: 5
                                        damping: 0.3 
                                    }
                                }
                            } 
                            Rectangle {
                                width:  powerprofilesContainer.visible ? 20 : 0 
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter
                                radius: performanceHover.hovered ? 16 : 4
                                color: "#ffb4ab"
                                Text {
                                    text: ""
                                    anchors.centerIn: parent
                                }
                                TapHandler {
                                    onTapped: {
                                        PowerProfiles.profile = PowerProfile.Performance
                                        batteryprogress.visible = true
                                        powerprofilesContainer.visible = false
                                    }
                                }
                                HoverHandler {
                                    id: performanceHover
                                }
                                Behavior on radius {
                                    NumberAnimation {
                                        duration: 100
                                    }
                                }
                                Behavior on width {
                                    SpringAnimation {
                                        spring: 5
                                        damping: 0.3 
                                    }
                                }
                            }
                        }
                    }
                    ProgressBar {
                        id: batteryprogress
                        value: root.batteryLevel / 100
                        width: 50
                        
                        anchors.verticalCenter: parent.verticalCenter 
                        background:  Rectangle {
                            width: 50
                            height: 25
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.centerIn: parent
                            radius: batteryHover.hovered ? 16 : 4 
                            bottomRightRadius: 16
                            topRightRadius: 16
                            color: Colors.md3.surface_container_highest
                            Behavior on radius {
                                NumberAnimation {
                                    duration: 100
                                }
                            }
                        }
                        contentItem: Item {
                            implicitWidth: 50 
                            implicitHeight: 25 

                            // Progress indicator for determinate state.
                            Rectangle {
                                width: batteryprogress.visualPosition * parent.width
                                height: parent.height
                                radius: 4
                                bottomRightRadius: 16
                                topRightRadius: 16
                                color: root.batteryLevel <= 20 ? "#ffb4ab" : Colors.md3.secondary_container
                                HoverHandler {
                                    id: batteryhighlighthover
                                }
                            }                         
                            Label {
                                id: battery
                                text: "<b>" + root.batteryText + "</b>"
                                anchors.centerIn: parent
                                color: Colors.md3.primary
                                font.pixelSize: batteryHover.hovered ? 12 : 0 
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 80
                                    }
                                }
                            }
                            
                        }
                        TapHandler {
                            onTapped: {
                                batteryprogress.visible = false
                                powerprofilesContainer.visible = true
                           }    
                       }
                       HoverHandler {
                           id: batteryHover
                       }
                    }
                }
            }    
        }
    }
        PanelWindow {
          // Left inverted corner
      Shape {
          id: leftcorner
          width: 30 
          rotation: 180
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
    rotation: 180 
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
    id: playerPopup
    implicitWidth: 380
    implicitHeight: 160
    anchors.right: true
    anchors.top: true
    margins {
        top: 36 
        right: 580
    }
    WlrLayershell.exclusionMode: WlrLayershell.Ignore
    visible: false
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Top
    // Refresh the progress display while playback is active.
    Timer {
        interval: 500
        running: root.mediaPlayer !== null && root.isPlaying
        repeat: true
        onTriggered: {
            if (root.mediaPlayer)
                root.position = root.mediaPlayer.position
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.rightMargin: 30
        anchors.leftMargin: 30
        color: Colors.md3.surface_container 
        radius: 0
        bottomLeftRadius: 16
        bottomRightRadius: 16

        HoverHandler {
            id: playerPopupHover

            onHoveredChanged: {
                root.playerPopupHovered = hovered

                if (hovered)
                    root.openPlayerPopup()
                else
                    root.schedulePlayerPopupClose()
            }
        }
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
                            parent.rotation = (parent.rotation + 10) % 360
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
                            if (root.mediaPlayer &&
                                root.mediaPlayer.canGoPrevious)
                                root.mediaPlayer.previous()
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
                            if (root.mediaPlayer &&
                                root.mediaPlayer.canTogglePlaying)
                                root.mediaPlayer.togglePlaying()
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
                            if (root.mediaPlayer &&
                                root.mediaPlayer.canGoNext)
                                root.mediaPlayer.next()
                        }
                    }
                }        

            }
        }
    }
}

    // Native Quickshell NetworkManager Wi-Fi popup
    PopupWindow {
        id: wifiPopup
        visible: false
        color: "transparent"
        property real uiScale: bar.screen
            ? Math.max(0.75, Math.min(1.5, bar.screen.width / 1920))
            : 1.0
        implicitWidth: 350 * uiScale
        implicitHeight: Math.min(wifiContent.implicitHeight + 28,
                         (bar.screen ? bar.screen.height : 900) * 0.75)
        anchor.item: wifiContainer
        anchor.rect.x: 0
        anchor.rect.y: wifiContainer.height + 8

        Rectangle {
            anchors.fill: parent
            radius: 20
            color: Colors.md3.surface_container
            clip: true

            ColumnLayout {
                id: wifiContent
                anchors.fill: parent
                anchors.margins: 14 * wifiPopup.uiScale
                spacing: 10 * wifiPopup.uiScale

                RowLayout {
                    Layout.fillWidth: true

                    Label {
                        text: "Network"
                        color: Colors.md3.primary
                        font.pixelSize: 20 * wifiPopup.uiScale
                        font.bold: true
                        Layout.fillWidth: true
                    }

                    Switch {
                        id: networkSwitch
                        checked: Networking.wifiEnabled
                        onToggled: Networking.wifiEnabled = checked
                        indicator: Rectangle {
        implicitWidth: 48
        implicitHeight: 26
        x: networkSwitch.leftPadding
        y: parent.height / 2 - height / 2
        radius: 13
        color: networkSwitch.checked ? Colors.md3.primary : Colors.md3.surface_container_highest
        border.color: networkSwitch.checked ? Colors.md3.primary : Colors.md3.outline

        Rectangle {
            x: networkSwitch.checked ? parent.width - width - 5 : 5 
            width: networkSwitch.checked ? 20 : 15
            height: networkSwitch.checked ? 20 : 15
            radius: 13
            anchors.verticalCenter: parent.verticalCenter
            color: networkSwitch.checked ? Colors.md3.on_primary : Colors.md3.outline 
            Behavior on x {
                NumberAnimation {
                    duration: 100
                    easing.type: Easing.OutQuad
                }
            }
        }
    }
                    }
                } 
                
                ListView {
                    id: wifiNetworkList
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(
                        Math.max(0, count * (58 + spacing) * wifiPopup.uiScale),
                        (bar.screen ? bar.screen.height : 900) * 0.55
                    )
                    clip: true
                    spacing: 5 * wifiPopup.uiScale
                    model: root.wifiDevice ? root.wifiDevice.networks : null

                    delegate: Rectangle {
                        required property var modelData
                        required property var index
                        width: wifiNetworkList.width
                        height: 58 * wifiPopup.uiScale
                        radius: modelData.connected 
                            ? 32
                            : 8
                        topLeftRadius: index === 0
                            ? 32
                            : modelData.connected ? 32 : mainHover.hovered ? 32 : 8

                        topRightRadius: index === 0
                            ? 32
                            : modelData.connected ? 32 : mainHover.hovered ? 32 : 8 

                        bottomLeftRadius: index === ListView.view.count - 1 
                            ? 32
                            : modelData.connected ? 32 : mainHover.hovered ? 32 : 8

                        bottomRightRadius: index === ListView.view.count - 1 
                            ? 32
                            : modelData.connected ? 32 : mainHover.hovered ? 32 : 8

                        color: modelData.connected
                            ? Colors.md3.secondary_container
                            : Colors.md3.surface_container_high
                        HoverHandler {
                                id: mainHover
                            }
                            Behavior on topLeftRadius {
                                NumberAnimation {
                                    duration: 100
                                }
                            }
                            Behavior on topRightRadius {
                                NumberAnimation {
                                    duration: 100
                                }
                            }
                            Behavior on bottomLeftRadius {
                                NumberAnimation {
                                    duration: 100
                                }
                            }
                            Behavior on bottomRightRadius {
                                NumberAnimation {
                                    duration: 100
                                }
                            }
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 9 * wifiPopup.uiScale
                            spacing: 8 * wifiPopup.uiScale

                            Label {
                                text: modelData.signalStrength >= 0.7
                                    ? "󰤨"
                                    : modelData.signalStrength >= 0.35
                                        ? "󰤢" : "󰤟"
                                color: Colors.md3.on_surface_variant
                                font.pixelSize: 20
                                Layout.leftMargin: 10
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Label {
                                    text: modelData.name
                                    color: Colors.md3.on_surface
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Button {
                                text: modelData.connected
                                    ? "Connected"
                                    : modelData.stateChanging
                                        ? "..."
                                        : "Connect"
                                enabled: !modelData.connected && !modelData.stateChanging

                                onClicked: {
                                    root.selectedWifiNetwork = modelData
                                    root.wifiNeedsPassword = false
                                    root.wifiStatus = ""
                                    modelData.connect()
                                }
                                contentItem: Text {
        text: "  " + parent.text + "  "
        font: parent.font
        color: parent.text === "Connected"? Colors.md3.on_surface : Colors.md3.on_primary
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideMiddle
        opacity: parent.text === "Connected" ? 0.38 : 1
    }

    background: Rectangle {
        implicitHeight: 32 
        opacity: parent.text === "Connected" ?  0.12 : 1
        radius: 32
        color: parent.text === "Connected" ? Colors.md3.on_surface : Colors.md3.primary

    }
                            }
                        }

                        Connections {
                            target: modelData

                            function onConnectionFailed(reason) {
                                root.selectedWifiNetwork = modelData
                                root.wifiNeedsPassword = true
                                root.wifiStatus = "Password required or connection failed."
                            }
                        }
                    }
                }

                // Shown when NetworkManager reports that credentials are needed.
                ColumnLayout {
                    visible: root.wifiNeedsPassword
                    Layout.fillWidth: true
                    spacing: 6

                    Label {
                        text: root.selectedWifiNetwork
                            ? "Password for " + root.selectedWifiNetwork.name
                            : "Wi-Fi password"
                        color: Colors.md3.on_surface
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        TextField {
                            id: wifiPasswordField
                            Layout.fillWidth: true
                            placeholderText: "Password"
                            echoMode: TextInput.Password
                            onAccepted: root.wifiConnectWithPassword()
                            implicitWidth: 0
                            padding: 10 * wifiPopup.uiScale
                            focus: true
                            inputMethodHints: Qt.ImhSensitiveData
                            leftPadding: 20
                            rightPadding: 20
                            color: "transparent"
                            cursorVisible: false
                            horizontalAlignment: TextInput.AlignHCenter
                            // Try to unlock when enter is pressed.
                        }

                        Button {
                            text: "Go"
                            onClicked: root.wifiConnectWithPassword()
                        }
                    }
                }
            }
        }
    }

    function wifiConnectWithPassword() {
        if (!root.selectedWifiNetwork || !wifiPasswordField.text)
            return

        root.wifiStatus = "Connecting..."
        root.selectedWifiNetwork.connectWithPsk(wifiPasswordField.text)
        wifiPasswordField.text = ""
        root.wifiNeedsPassword = false
    }
}

