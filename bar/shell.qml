//@ pragma IconTheme Papirus

import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import QtQuick.Layouts
import Quickshell.Bluetooth
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "./components/"
import "Colors.qml"
import "Settings.qml"
import M3Shapes
import Quickshell.Networking
import Qt5Compat.GraphicalEffects
import QtQuick.Shapes
import QtQuick.Controls
import Quickshell.Services.Pipewire
ShellRoot {
    id: root
    property var wifiDevice: {
        if (!Networking.devices || !Networking.devices.values)
            return null;
        for (const device of Networking.devices.values) {
            if (device.type === DeviceType.Wifi)
                return device;
        }
        return null;
    }

    property bool wifiButtonHovered: false
    property bool wifiPopupHovered: false

    property string wifiname: {
        if (!wifiDevice)
            return "No Wi-Fi 󰤭";
        if (!wifiDevice.networks || !wifiDevice.networks.values)
            return "";
        for (const network of wifiDevice.networks.values) {
            if (network.connected)
                return network.name;
        }
        return "";
    }

    property string volumeText: "--%"
    property int batteryLevel: 0
    property string batteryText: "--"

    property var mediaPlayer: (Mpris.players && Mpris.players.values) ? (Mpris.players.values[0] ?? null) : null
    property string trackTitle: mediaPlayer ? (mediaPlayer.trackTitle || "Unknown title") : "No media playing"
    property string trackArtist: mediaPlayer ? (mediaPlayer.trackArtist || "") : ""
    property string artUrl: mediaPlayer ? (mediaPlayer.trackArtUrl || "") : ""
    property bool isPlaying: mediaPlayer ? mediaPlayer.isPlaying : false
    property real position: mediaPlayer ? mediaPlayer.position : 0
    property real length: mediaPlayer ? mediaPlayer.length : 0

    onMediaPlayerChanged: {
        if (!mediaPlayer) {
            playerPopupCloseTimer.stop();
        }
    }
    function syncWifiPopupState() {
        if (root.wifiButtonHovered || root.wifiPopupHovered || wifiPopup.visible) {
            wifiCloseTimer.stop();
        }
    }

    Timer {
        id: wifiCloseTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (!root.wifiButtonHovered && !root.wifiPopupHovered) {
                wifiPopup.visible = false;
            }
        }
    }

    Timer {
        id: playerPopupCloseTimer
        interval: 200
        repeat: false
        onTriggered: {
            if (!root.mediaPlayer)
                playerPopup.visible = false;
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            if (!audioProc.running)
                audioProc.running = true;
            if (!batteryProc.running)
                batteryProc.running = true;
        }
    }

    Process {
        id: workspaceProc
        property string luaText: ""
        command: ["hyprctl", "eval", luaText]
    }

    Process {
        id: audioProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data) {
                    let parts = data.trim().split(/\s+/);
                    if (parts.length >= 2) {
                        let vol = Math.round(parseFloat(parts[1]) * 100);
                        let isMuted = data.includes("[MUTED]");
                        root.volumeText = isMuted || vol === 0 ? "muted" : "volume";
                    }
                }
            }
        }
    }

    Process {
        id: batteryProc
        command: ["sh", "-c", "cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -1"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data && data.trim() !== "") {
                    root.batteryText = data.trim();
                    root.batteryLevel = Math.max(0, Math.min(100, parseInt(data.trim(), 10) || 0));
                } else {
                    root.batteryText = "N/A";
                    root.batteryLevel = 0;
                }
            }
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

            property bool trackArtHovered: false
            property bool playerPopupHovered: false

            function openPlayerPopup() {
                playerCloseTimer.stop();
                if (root.mediaPlayer)
                    playerPopup.visible = true;
            }

            function schedulePlayerPopupClose() {
                playerCloseTimer.restart();
            }

            Connections {
                target: root
                function onMediaPlayerChanged() {
                    if (!root.mediaPlayer) {
                        bar.trackArtHovered = false;
                        bar.playerPopupHovered = false;
                        playerPopup.visible = false;
                    }
                }
            }

            Timer {
                id: playerCloseTimer
                interval: 250
                repeat: false
                onTriggered: {
                    if (!root.mediaPlayer || (!bar.trackArtHovered && !bar.playerPopupHovered))
                        playerPopup.visible = false;
                }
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

            implicitHeight: Settings.data?.bar?.height ?? 32
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                color: Colors.md3.surface_container
                border.color: Colors.md3.primary_container
                border.width: 0
                radius: 0

                Row {
                    id: leftSection
                    anchors.left: parent.left
                    anchors.leftMargin: 25
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 19

                    Rectangle {
                        width: workspaceRow.width + 4
                        height: workspaceRow.height
                        radius: 16
                        color: Colors.md3.secondary_container
                        visible: Settings.data?.bar?.show_workspaces ?? true

                        Behavior on width {
                            NumberAnimation {
                                duration: 100
                            }
                        }

                        Row {
                            id: workspaceRow
                            spacing: 20
                            anchors.centerIn: parent

                            Repeater {
                                model: Hyprland.workspaces

                                Item {
                                    id: workspaceItem
                                    width: workspacetext.width + 8
                                    height: 24

                                    property int wsId: index + 1
                                    property bool isActive: (Hyprland.focusedWorkspace?.id ?? -1) === workspaceItem.wsId
                                    property var workspaceClients: {
                                        if (!Hyprland.toplevels || !Hyprland.toplevels.values)
                                            return [];
                                        return Hyprland.toplevels.values.filter(toplevel => {
                                            return toplevel.workspace && toplevel.workspace.id === workspaceItem.wsId;
                                        });
                                    }

                                    readonly property var roundedShapes: [MaterialShape.Square, MaterialShape.Arch, MaterialShape.SemiCircle, MaterialShape.Oval, MaterialShape.Triangle, MaterialShape.Gem, MaterialShape.Sunny]
                            
                                    // Returns { kind: "material" | "nerd", value: string }
                                    // Uses Material Symbols Rounded when mapped, or falls back to Nerd Font
                                    function getAppIcon(className) {
                                        if (!className)
                                            return null;
                                        var lowerClass = className.toLowerCase();

                                        if (lowerClass.includes("nvim") || lowerClass.includes("cursor"))
                                            return {
                                                kind: "material",
                                                value: "code"
                                            };
                                        if (lowerClass.includes("firefox") || lowerClass.includes("zen"))
                                            return {
                                                kind: "material",
                                                value: "language"
                                            };
                                        if (lowerClass.includes("chromium") || lowerClass.includes("chrome"))
                                            return {
                                                kind: "material",
                                                value: "public"
                                            };
                                        if (lowerClass.includes("terminal") || lowerClass.includes("kitty") || lowerClass.includes("alacritty") || lowerClass.includes("foot") || lowerClass.includes("ghostty") || lowerClass.includes("wezterm")) {
                                            // Use "terminal_2" when supported by your font; otherwise swap to { kind: "nerd", value: "" }
                                            return {
                                                kind: "nerd",
                                                value: ""
                                            };
                                        }
                                        if (lowerClass.includes("discord") || lowerClass.includes("vesktop"))
                                            return {
                                                kind: "material",
                                                value: "forum"
                                            };
                                        if (lowerClass.includes("spotify"))
                                            return {
                                                kind: "material",
                                                value: "music_note"
                                            };
                                        if (lowerClass.includes("thunar") || lowerClass.includes("nautilus") || lowerClass.includes("dolphin"))
                                            return {
                                                kind: "material",
                                                value: "folder"
                                            };
                                        if (lowerClass.includes("steam"))
                                            return {
                                                kind: "material",
                                                value: "sports_esports"
                                            };
                                        if (lowerClass.includes("assistant"))
                                            return {
                                                kind: "material",
                                                value: "smart_toy"
                                            };
                                        if (lowerClass.includes("lyrics"))
                                            return {
                                                kind: "material",
                                                value: "queue_music"
                                            };

                                        return {
                                            kind: "nerd",
                                            value: ""
                                        };
                                    }
                                    Rectangle {
                                        id: workspacetext
                                        width: innerIconRow.width
                                        height: 20
                                        radius: 32
                                        rotation: workspaceItem.isActive ? 0 : 0
                                        color: "transparent"
                                        anchors.centerIn: parent

                                        Behavior on rotation {
                                            SpringAnimation {
                                                spring: 4
                                                damping: 0.5
                                                mass: 4
                                            }
                                        }

                                        Row {
                                            id: innerIconRow
                                            spacing: 6
                                            anchors.centerIn: parent

                                            Rectangle {
                                                visible: !workspaceItem.isActive
                                                color: Colors.md3.surface_container
                                                width: 10
                                                height: 10
                                                radius: 16
                                            }

                                            Repeater {
                                                model: workspaceItem.isActive ? (workspaceItem.workspaceClients.length > 0 ? workspaceItem.workspaceClients : [null]) : []

                                                delegate: Item {
                                                    width: 20
                                                    height: 20

                                                    property var client: modelData
                                                    property string clientClass: client ? (client.lastIpcObject?.class ?? client.wayland?.appId ?? "") : ""
                                                    property var iconSpec: client ? workspaceItem.getAppIcon(clientClass) : null
                                                    property bool isMaterial: iconSpec && iconSpec.kind === "material"
                                                    property bool isNerd: iconSpec && iconSpec.kind === "nerd"
                                                    property string systemIconPath: client ? Quickshell.iconPath(clientClass, true) : ""

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        onClicked: {
                                                            var text = "'hl.dispatch(hl.dsp.focus({ workspace = \"%1\" }))'";
                                                            root.workspaceProc.luaText = text.arg(workspaceItem.wsId);
                                                            root.workspaceProc.running = true;
                                                        }
                                                    }

                                                    MaterialShape {
                                                        width: 15
                                                        height: 15
                                                        anchors.centerIn: parent
                                                        color: Colors.md3.primary
                                                        visible: !client || (!isMaterial && !isNerd && systemIconPath === "")
                                                        shape: workspaceItem.roundedShapes[index % workspaceItem.roundedShapes.length]
                                                        animationDuration: 500
                                                        animationEasing.type: Easing.OutBounce
                                                    }

                                                    // Material Symbols icon when available
                                                    Icon {
                                                        anchors.centerIn: parent
                                                        name: isMaterial ? iconSpec.value : ""
                                                        size: 18
                                                        filled: workspaceItem.isActive
                                                        color: Colors.md3.primary
                                                        visible: client && isMaterial
                                                    }

                                                    // Nerd Font fallback when no Material icon is mapped
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: isNerd ? iconSpec.value : ""
                                                        font.family: "NotoSansM Nerd Font"
                                                        font.pixelSize: 16
                                                        horizontalAlignment: Text.AlignHCenter
                                                        verticalAlignment: Text.AlignVCenter
                                                        color: Colors.md3.primary
                                                        visible: client && isNerd
                                                    }

                                                    // System icon fallback if iconSpec is null and system icon exists
                                                    Item {
                                                        anchors.centerIn: parent
                                                        width: 16
                                                        height: 16
                                                        visible: client && !iconSpec && systemIconPath !== ""

                                                        Image {
                                                            id: sysImage
                                                            source: systemIconPath
                                                            anchors.fill: parent
                                                            sourceSize.width: 16
                                                            sourceSize.height: 16
                                                            smooth: true
                                                            layer.enabled: true
                                                            visible: false
                                                        }

                                                        ColorOverlay {
                                                            anchors.fill: sysImage
                                                            source: sysImage
                                                            color: Colors.md3.primary
                                                        }
                                                    }
                                                }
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
                        visible: Settings.data?.bar?.show_windowtitle ?? true

                        Behavior on width {
                            NumberAnimation {
                                duration: 100
                            }
                        }

                        Text {
                            id: activeWindow
                            anchors.centerIn: parent
                            text: (Hyprland.activeToplevel && Hyprland.activeToplevel.workspace && Hyprland.focusedWorkspace && Hyprland.activeToplevel.workspace.id === Hyprland.focusedWorkspace.id) ? (Hyprland.activeToplevel.title || "Desktop") : "Desktop"
                            color: Colors.md3.primary
                            font.pixelSize: 14
                        }
                    }
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10
                    Rectangle {
                        width: weather.width + 20
                        height: 25
                        anchors.verticalCenter: parent.verticalCenter
                        radius: 16
                        color: Colors.md3.secondary_container
                        Weather {
                            id: weather
                            anchors.centerIn: parent
                        }
                    }
                    Rectangle {
                        height: 25
                        width: clock.width + 20
                        radius: 16
                        color: Colors.md3.secondary_container
                        visible: Settings.data?.bar?.show_clock ?? true

                        Label {
                            id: clock
                            anchors.centerIn: parent
                            color: Colors.md3.primary
                            font.pixelSize: 14
                            font.letterSpacing: 2
                            font.weight: Font.Bold

                            property var date: new Date()

                            Timer {
                                running: true
                                repeat: true
                                interval: 1000
                                onTriggered: clock.date = new Date()
                            }

                            text: {
                                const hours = clock.date.getHours().toString().padStart(2, '0');
                                const minutes = clock.date.getMinutes().toString().padStart(2, '0');
                                return `  <b>${hours} ${minutes}</b>  `;
                            }

                            Behavior on rotation {
                                SpringAnimation {
                                    spring: 10
                                    damping: 0.7
                                    mass: 3
                                }
                            }

                            Timer {
                                id: rotateTimer
                                interval: 40
                                running: false
                                repeat: true
                                onRunningChanged: {
                                    if (!running)
                                        clock.rotation = 0;
                                }
                                onTriggered: clock.rotation = (clock.rotation + 90) % 360
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: rotateTimer.running = !rotateTimer.running
                            }
                        }
                    }

                    Item {
                        id: trackartContainer
                        anchors.verticalCenter: parent.verticalCenter
                        width: visible ? 27 : 0
                        height: 27
                        visible: (Settings.data?.bar?.show_player ?? true) && root.mediaPlayer !== null

                        Image {
                            anchors.fill: parent
                            source: root.artUrl || ""
                            fillMode: Image.PreserveAspectCrop
                        }

                        HoverHandler {
                            onHoveredChanged: {
                                bar.trackArtHovered = hovered;
                                if (hovered)
                                    bar.openPlayerPopup();
                                else
                                    bar.schedulePlayerPopupClose();
                            }
                        }

                        TapHandler {
                            onTapped: {
                                if (playerPopup.visible)
                                    playerPopup.visible = false;
                                else
                                    bar.openPlayerPopup();
                            }
                        }
                    }
                }

                Row {
                    id: rightSection
                    anchors.right: parent.right
                    anchors.rightMargin: 25
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    property int layoutTick: 0

                    function isBarItem(child, target) {
                        if (!child || child === target)
                            return false;
                        if (child === wifiPopup)
                            return false;
                        if (!child.visible || child.width <= 0)
                            return false;
                        return true;
                    }

                    function isFirstVisible(item, _tick) {
                        if (!item || !item.visible || item.width <= 0)
                            return false;
                        for (var i = 0; i < rightSection.children.length; i++) {
                            var child = rightSection.children[i];
                            if (!isBarItem(child, item))
                                continue;
                            if (child.x < item.x - 0.5)
                                return false;
                        }
                        return true;
                    }

                    function isLastVisible(item, _tick) {
                        if (!item || !item.visible || item.width <= 0)
                            return false;
                        for (var i = 0; i < rightSection.children.length; i++) {
                            var child = rightSection.children[i];
                            if (!isBarItem(child, item))
                                continue;
                            if (child.x > item.x + 0.5)
                                return false;
                        }
                        return true;
                    }
                    Rectangle {
                        height: 25
                        width: tray.width + 20
                        color: Colors.md3.secondary_container
                        readonly property bool isFirst: rightSection.isFirstVisible(this, rightSection.layoutTick)
                        readonly property bool isLast: rightSection.isLastVisible(this, rightSection.layoutTick)
                        readonly property real hoverRadius: trayHover.hovered ? 16 : 4
                        topLeftRadius: isFirst ? 16 : hoverRadius
                        bottomLeftRadius: isFirst ? 16 : hoverRadius
                        topRightRadius: isLast ? 16 : hoverRadius
                        bottomRightRadius: isLast ? 16 : hoverRadius
                        Behavior on topLeftRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on bottomLeftRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on topRightRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on bottomRightRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        HoverHandler {
                            id: trayHover
                        }
                        Tray {
                            id: tray
                            iconSize: 18
                            anchors.centerIn: parent
                        }
                    }
                    Rectangle {
                        id: wifiContainer
                        readonly property bool isFirst: rightSection.isFirstVisible(this, rightSection.layoutTick)
                        readonly property bool isLast: rightSection.isLastVisible(this, rightSection.layoutTick)
                        readonly property real hoverRadius: wifiHover.hovered ? 16 : 4

                        width: wifiText.width + 24
                        height: 25
                        color: Colors.md3.secondary_container
                        visible: Settings.get("bar.show_network", true)
                        onVisibleChanged: rightSection.layoutTick++

                        topLeftRadius: isFirst ? 16 : hoverRadius
                        bottomLeftRadius: isFirst ? 16 : hoverRadius
                        topRightRadius: isLast ? 16 : hoverRadius
                        bottomRightRadius: isLast ? 16 : hoverRadius

                        Behavior on topLeftRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on bottomLeftRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on topRightRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on bottomRightRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter

                            Label {
                                id: wifiText
                                anchors.verticalCenter: parent.verticalCenter
                                color: Colors.md3.primary
                                font.pixelSize: 14
                                text: "   " + root.wifiname + "   "
                            }

                            Icon {
                                id: wifiStrengthIcon
                                anchors.verticalCenter: parent.verticalCenter

                                readonly property var wifiDevice: {
                                    if (root.wifiDevice)
                                        return root.wifiDevice;
                                    const devs = Networking.devices?.values ?? [];
                                    for (let i = 0; i < devs.length; i++) {
                                        if (devs[i] && devs[i].networks !== undefined)
                                            return devs[i];
                                    }
                                    return null;
                                }

                                readonly property var activeNetwork: {
                                    const nets = wifiDevice?.networks?.values ?? wifiDevice?.networks ?? [];
                                    for (let i = 0; i < nets.length; i++) {
                                        if (nets[i] && nets[i].connected)
                                            return nets[i];
                                    }
                                    return null;
                                }

                                readonly property real strength: activeNetwork ? activeNetwork.signalStrength : 0
                                readonly property bool isConnected: activeNetwork !== null

                                name: {
                                    if (!Networking.wifiEnabled)
                                        return "wifi_off";
                                    if (!isConnected || strength <= 0.05)
                                        return "signal_wifi_0_bar";
                                    if (strength >= 0.75)
                                        return "wifi";
                                    if (strength >= 0.45)
                                        return "wifi_2_bar";
                                    if (strength >= 0.2)
                                        return "wifi_1_bar";
                                    return "wifi_1_bar";
                                }

                                filled: isConnected && strength > 0.05
                                color: Colors.md3.primary
                                size: 16
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                wifiPopup.visible = !wifiPopup.visible;
                                if (wifiPopup.visible && root.wifiDevice) {
                                    root.wifiDevice.scannerEnabled = true;
                                }
                            }
                        }

                        HoverHandler {
                            id: wifiHover
                            onHoveredChanged: {
                                root.wifiButtonHovered = hovered;
                                root.syncWifiPopupState();
                            }
                        }
                    }

                    PopupWindow {
                        id: wifiPopup
                        visible: false
                        color: "transparent"
                        property real uiScale: 1.0
                        property string activeTab: "wifi"

                        implicitWidth: 350 * uiScale + 20
                        implicitHeight: Math.min(wifiContent.implicitHeight + 42, 700) + 40
                        anchor.item: wifiContainer
                        anchor.rect.x: 0
                        anchor.rect.y: wifiContainer.height + 6

                        Shape {
                            width: 20
                            height: 20
                            rotation: 180
                            z: 10
                            antialiasing: true
                            anchors.left: parent.left
                            anchors.top: parent.top

                            ShapePath {
                                strokeWidth: 0
                                fillColor: Colors.md3.surface_container
                                startX: 0
                                startY: 0
                                PathArc {
                                    x: 20
                                    y: 20
                                    radiusX: 20
                                    radiusY: 20
                                    direction: PathArc.Counterclockwise
                                }
                                PathLine {
                                    x: 0
                                    y: 20
                                }
                                PathLine {
                                    x: 0
                                    y: 0
                                }
                            }
                        }

                        Shape {
                            width: 20
                            height: 20
                            rotation: 90
                            z: 10
                            antialiasing: true
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 20
                            anchors.rightMargin: 5

                            ShapePath {
                                strokeWidth: 0
                                fillColor: Colors.md3.surface_container
                                startX: 0
                                startY: 20
                                PathArc {
                                    x: 20
                                    y: 0
                                    radiusX: 20
                                    radiusY: 20
                                    direction: PathArc.Clockwise
                                }
                                PathLine {
                                    x: 0
                                    y: 0
                                }
                                PathLine {
                                    x: 0
                                    y: 20
                                }
                            }
                        }

                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.bottomMargin: 20
                            clip: false
                            Rectangle {
                                id: popupContentWrapper
                                width: parent.width
                                height: wifiContent.implicitHeight + 42
                                radius: 0
                                bottomLeftRadius: 16
                                color: Colors.md3.surface_container
                                y: -20

                                states: [
                                    State {
                                        name: "open"
                                        when: wifiPopup.visible
                                        PropertyChanges {
                                            target: popupContentWrapper
                                            y: 0
                                        }
                                    }
                                ]

                                transitions: [
                                    Transition {
                                        from: ""
                                        to: "open"
                                        NumberAnimation {
                                            property: "y"
                                            duration: 220
                                            easing.type: Easing.OutCubic
                                        }
                                    },
                                    Transition {
                                        from: "open"
                                        to: ""
                                        NumberAnimation {
                                            property: "y"
                                            duration: 180
                                            easing.type: Easing.InCubic
                                        }
                                    }
                                ]

                                HoverHandler {
                                    onHoveredChanged: {
                                        root.wifiPopupHovered = hovered;
                                        root.syncWifiPopupState();
                                    }
                                }

                                ColumnLayout {
                                    id: wifiContent
                                    anchors.fill: parent
                                    anchors.margins: 14 * wifiPopup.uiScale
                                    spacing: 10 * wifiPopup.uiScale

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Row {
                                            spacing: 60
                                            Layout.fillWidth: true

                                            Item {
                                                width: 10
                                                height: 10
                                            }

                                            Column {
                                                spacing: 4

                                                Button {
                                                    id: wifiButton
                                                    onClicked: wifiPopup.activeTab = "wifi"
                                                    leftPadding: 20
                                                    rightPadding: 20
                                                    contentItem: Icon {
                                                        anchors.centerIn: parent
                                                        name: "wifi"
                                                        size: 18 * wifiPopup.uiScale
                                                        filled: wifiPopup.activeTab === "wifi"
                                                        color: wifiPopup.activeTab === "wifi" ? Colors.md3.on_secondary_container : Colors.md3.on_surface_variant
                                                    }
                                                    background: Rectangle {
                                                        id: wifiButtonBackground
                                                        color: wifiPopup.activeTab === "wifi" ? Colors.md3.secondary_container : "transparent"
                                                        radius: 16
                                                        implicitWidth: 64
                                                        implicitHeight: 36
                                                    }
                                                }

                                                Text {
                                                    anchors.horizontalCenter: wifiButton.horizontalCenter
                                                    text: "Wifi"
                                                    font.pixelSize: 12
                                                    font.weight: Font.Medium
                                                    color: Colors.md3.secondary
                                                }
                                            }

                                            Column {
                                                spacing: 4

                                                Button {
                                                    id: bluetoothButton
                                                    onClicked: wifiPopup.activeTab = "bluetooth"
                                                    leftPadding: 20
                                                    rightPadding: 20
                                                    contentItem: Icon {
                                                        anchors.centerIn: parent
                                                        name: "bluetooth"
                                                        size: 18 * wifiPopup.uiScale
                                                        filled: wifiPopup.activeTab === "bluetooth"
                                                        color: wifiPopup.activeTab === "bluetooth" ? Colors.md3.on_secondary_container : Colors.md3.on_surface_variant
                                                    }
                                                    background: Rectangle {
                                                        color: wifiPopup.activeTab === "bluetooth" ? Colors.md3.secondary_container : "transparent"
                                                        radius: 16
                                                        implicitWidth: 64
                                                        implicitHeight: 36
                                                    }
                                                }

                                                Text {
                                                    anchors.horizontalCenter: bluetoothButton.horizontalCenter
                                                    text: "Bluetooth"
                                                    font.pixelSize: 12
                                                    font.weight: Font.Medium
                                                    color: Colors.md3.secondary
                                                }
                                            }
                                        }

                                        Switch {
                                            id: networkSwitch
                                            checked: wifiPopup.activeTab === "wifi" ? Networking.wifiEnabled : (Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.powered : false)
                                            onToggled: {
                                                if (wifiPopup.activeTab === "wifi") {
                                                    Networking.wifiEnabled = checked;
                                                } else if (Bluetooth.defaultAdapter) {
                                                    Bluetooth.defaultAdapter.powered = checked;
                                                }
                                            }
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
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    ListView {
                                        id: wifiNetworkList
                                        visible: wifiPopup.activeTab === "wifi"
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: visible ? Math.min(Math.max(0, count * 58), 350) : 0
                                        clip: true
                                        spacing: 5 * wifiPopup.uiScale
                                        model: root.wifiDevice ? root.wifiDevice.networks : null

                                        delegate: Rectangle {
                                            required property var modelData
                                            width: wifiNetworkList.width
                                            height: 58 * wifiPopup.uiScale
                                            radius: modelData.connected ? 32 : 8
                                            color: modelData.connected ? Colors.md3.secondary_container : Colors.md3.surface_container_high

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.margins: 9 * wifiPopup.uiScale
                                                spacing: 8 * wifiPopup.uiScale

                                                Icon {
                                                    name: modelData.signalStrength >= 0.7 ? "wifi" : modelData.signalStrength >= 0.35 ? "wifi_2_bar" : "wifi_1_bar"
                                                    size: 20
                                                    filled: modelData.connected
                                                    color: Colors.md3.on_surface_variant
                                                    Layout.leftMargin: 10
                                                }

                                                Label {
                                                    text: modelData.name
                                                    color: Colors.md3.on_surface
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }

                                                Button {
                                                    text: modelData.connected ? "Connected" : modelData.stateChanging ? "..." : "Connect"
                                                    enabled: !modelData.connected && !modelData.stateChanging
                                                    onClicked: modelData.connect()
                                                    contentItem: Text {
                                                        text: "  " + parent.text + "  "
                                                        font: parent.font
                                                        color: parent.text === "Connected" ? Colors.md3.on_surface : Colors.md3.on_primary
                                                        horizontalAlignment: Text.AlignHCenter
                                                        verticalAlignment: Text.AlignVCenter
                                                    }
                                                    background: Rectangle {
                                                        implicitHeight: 32
                                                        opacity: parent.text === "Connected" ? 0.12 : 1
                                                        radius: 32
                                                        color: parent.text === "Connected" ? Colors.md3.on_surface : Colors.md3.primary
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    ListView {
                                        id: btDeviceList
                                        visible: wifiPopup.activeTab === "bluetooth"
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: visible ? Math.min(Math.max(0, count * 58), 350) : 0
                                        clip: true
                                        spacing: 5 * wifiPopup.uiScale
                                        model: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.devices : null

                                        delegate: Rectangle {
                                            required property var modelData
                                            width: btDeviceList.width
                                            height: 58 * wifiPopup.uiScale
                                            radius: modelData.connected ? 32 : 8
                                            color: modelData.connected ? Colors.md3.secondary_container : Colors.md3.surface_container_high

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.margins: 9 * wifiPopup.uiScale
                                                spacing: 8 * wifiPopup.uiScale

                                                Icon {
                                                    name: modelData.connected ? "bluetooth_connected" : "bluetooth"
                                                    size: 20
                                                    filled: modelData.connected
                                                    color: Colors.md3.on_surface_variant
                                                    Layout.leftMargin: 10
                                                }

                                                Label {
                                                    text: modelData.name || "Unknown Device"
                                                    color: Colors.md3.on_surface
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }

                                                Button {
                                                    text: modelData.connected ? "Connected" : "Connect"
                                                    onClicked: {
                                                        if (modelData.connected)
                                                            modelData.disconnect();
                                                        else
                                                            modelData.connect();
                                                    }
                                                    contentItem: Text {
                                                        text: "  " + parent.text + "  "
                                                        font: parent.font
                                                        color: parent.text === "Connected" ? Colors.md3.on_surface : Colors.md3.on_primary
                                                        horizontalAlignment: Text.AlignHCenter
                                                        verticalAlignment: Text.AlignVCenter
                                                    }
                                                    background: Rectangle {
                                                        implicitHeight: 32
                                                        opacity: parent.text === "Connected" ? 0.12 : 1
                                                        radius: 32
                                                        color: parent.text === "Connected" ? Colors.md3.on_surface : Colors.md3.primary
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: volumeContainer
                        readonly property bool isFirst: rightSection.isFirstVisible(this, rightSection.layoutTick)
                        readonly property bool isLast: rightSection.isLastVisible(this, rightSection.layoutTick)
                        readonly property real hoverRadius: volumeHover.hovered ? 16 : 4

                        width: volumeModule.width
                        height: 25
                        color: Colors.md3.secondary_container
                        visible: Settings.get("bar.show_volume", true)
                        onVisibleChanged: rightSection.layoutTick++

                        topLeftRadius: isFirst ? 16 : hoverRadius
                        bottomLeftRadius: isFirst ? 16 : hoverRadius
                        topRightRadius: isLast ? 16 : hoverRadius
                        bottomRightRadius: isLast ? 16 : hoverRadius

                        Behavior on topLeftRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on bottomLeftRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on topRightRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on bottomRightRadius {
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
                                    NumberAnimation {
                                        duration: 150
                                    }
                                }
                            }

                            Icon {
                                id: volumeText
                                PwObjectTracker {
                                    objects: [Pipewire.defaultAudioSink]
                                }
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                property var volume: Pipewire.defaultAudioSink.audio.volume
                                property var muted: Pipewire.defaultAudioSink.audio.muted
                                name: {
                                    if (muted || volume <= 0)
                                        return "volume_off";
                                    if (volume < 0.34)
                                        return "volume_mute";
                                    if (volume < 0.67)
                                        return "volume_down";
                                    return "volume_up";
                                }

                                filled: true
                                color: Colors.md3.primary
                                size: 18
                            }
                        }
                    }

                    Rectangle {
                        id: backlightContainer
                        readonly property bool isFirst: rightSection.isFirstVisible(this, rightSection.layoutTick)
                        readonly property bool isLast: rightSection.isLastVisible(this, rightSection.layoutTick)
                        readonly property real hoverRadius: backlightHover.hovered ? 16 : 4

                        width: backlightModule.width
                        height: 25
                        color: Colors.md3.secondary_container
                        visible: Settings.get("bar.show_backlight", true)
                        onVisibleChanged: rightSection.layoutTick++

                        topLeftRadius: isFirst ? 16 : hoverRadius
                        bottomLeftRadius: isFirst ? 16 : hoverRadius
                        topRightRadius: isLast ? 16 : hoverRadius
                        bottomRightRadius: isLast ? 16 : hoverRadius

                        Behavior on topLeftRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on bottomLeftRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on topRightRadius {
                            NumberAnimation {
                                duration: 100
                            }
                        }
                        Behavior on bottomRightRadius {
                            NumberAnimation {
                                duration: 100
                            }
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
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.right: backlightIcon.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                height: 10
                                opacity: backlightHover.hovered ? 1 : 0
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 150
                                    }
                                }
                            }

                            Icon {
                                id: backlightIcon
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter

                                property real brightness: 0.75

                                Process {
                                    id: brightProc
                                    command: ["brightnessctl", "-m"]
                                    running: true

                                    stdout: SplitParser {
                                        onRead: data => {
                                            const parts = data.trim().split(",");
                                            if (parts.length >= 5) {
                                                const current = parseFloat(parts[2]);
                                                const max = parseFloat(parts[4]);
                                                if (max > 0)
                                                    backlightIcon.brightness = current / max;
                                            }
                                        }
                                    }
                                }

                                Timer {
                                    interval: 1000
                                    running: true
                                    repeat: true
                                    onTriggered: brightProc.running = true
                                }

                                name: {
                                    if (backlightIcon.brightness < 0.50)
                                        return "backlight_low";
                                    if (backlightIcon.brightness > 0.50)
                                        return "backlight_high";
                                    return "brightness_high";
                                }

                                filled: true
                                color: Colors.md3.primary
                                size: 16
                            }
                        }
                    }

                    Rectangle {
                        id: powerprofilesContainer
                        readonly property bool isFirst: rightSection.isFirstVisible(this, rightSection.layoutTick)
                        readonly property bool isLast: rightSection.isLastVisible(this, rightSection.layoutTick)

                        width: visible ? 85 : 0
                        height: 25
                        color: Colors.md3.secondary_container
                        visible: false
                        onVisibleChanged: rightSection.layoutTick++

                        topLeftRadius: isFirst ? 16 : 4
                        bottomLeftRadius: isFirst ? 16 : 4
                        topRightRadius: isLast ? 16 : 4
                        bottomRightRadius: isLast ? 16 : 4

                        Behavior on width {
                            SpringAnimation {
                                spring: 5
                                damping: 0.3
                            }
                        }

                        Row {
                            spacing: 5
                            anchors.centerIn: parent

                            Rectangle {
                                width: powerprofilesContainer.visible ? 20 : 0
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#a6d394"
                                radius: powerSaverHover.hovered ? 16 : 4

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

                                Text {
                                    text: ""
                                    anchors.centerIn: parent
                                }
                                HoverHandler {
                                    id: powerSaverHover
                                }
                                TapHandler {
                                    onTapped: {
                                        PowerProfiles.profile = PowerProfile.PowerSaver;
                                        batteryprogress.visible = true;
                                        powerprofilesContainer.visible = false;
                                    }
                                }
                            }

                            Rectangle {
                                width: powerprofilesContainer.visible ? 20 : 0
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter
                                radius: balancedHover.hovered ? 16 : 4
                                color: "#afc6ff"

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

                                Text {
                                    text: "󰗑"
                                    anchors.centerIn: parent
                                }
                                HoverHandler {
                                    id: balancedHover
                                }
                                TapHandler {
                                    onTapped: {
                                        PowerProfiles.profile = PowerProfile.Balanced;
                                        batteryprogress.visible = true;
                                        powerprofilesContainer.visible = false;
                                    }
                                }
                            }

                            Rectangle {
                                width: powerprofilesContainer.visible ? 20 : 0
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter
                                radius: performanceHover.hovered ? 16 : 4
                                color: "#ffb4ab"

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

                                Text {
                                    text: ""
                                    anchors.centerIn: parent
                                }
                                HoverHandler {
                                    id: performanceHover
                                }
                                TapHandler {
                                    onTapped: {
                                        PowerProfiles.profile = PowerProfile.Performance;
                                        batteryprogress.visible = true;
                                        powerprofilesContainer.visible = false;
                                    }
                                }
                            }
                        }
                    }
                    ProgressBar {
                        id: batteryprogress
                        readonly property bool isFirst: rightSection.isFirstVisible(this, rightSection.layoutTick)
                        readonly property bool isLast: rightSection.isLastVisible(this, rightSection.layoutTick)

                        readonly property bool isCharging: {
                            if (typeof UPower !== "undefined" && UPower.displayDevice) {
                                return UPower.displayDevice.state === UPowerDeviceState.Charging || (!UPower.onBattery && UPower.displayDevice.percentage < 1.0);
                            }
                            if (typeof UPower !== "undefined")
                                return !UPower.onBattery;
                            return Boolean(root.isCharging);
                        }

                        value: root.batteryLevel / 100
                        visible: Settings.get("bar.show_battery", true)
                        onVisibleChanged: rightSection.layoutTick++
                        width: 58
                        height: 25
                        anchors.verticalCenter: parent.verticalCenter

                        background: Rectangle {
                            anchors.fill: parent
                            readonly property real cornerRadius: batteryHover.hovered ? 16 : 4

                            topLeftRadius: batteryprogress.isFirst ? 16 : cornerRadius
                            bottomLeftRadius: batteryprogress.isFirst ? 16 : cornerRadius
                            topRightRadius: batteryprogress.isLast ? 16 : cornerRadius
                            bottomRightRadius: batteryprogress.isLast ? 16 : cornerRadius
                            color: Colors.md3.surface_container_highest

                            Behavior on topLeftRadius {
                                NumberAnimation {
                                    duration: 100
                                }
                            }
                            Behavior on bottomLeftRadius {
                                NumberAnimation {
                                    duration: 100
                                }
                            }
                            Behavior on topRightRadius {
                                NumberAnimation {
                                    duration: 100
                                }
                            }
                            Behavior on bottomRightRadius {
                                NumberAnimation {
                                    duration: 100
                                }
                            }
                        }

                        contentItem: Item {
                            implicitWidth: 58
                            implicitHeight: 25

                            Rectangle {
                                width: batteryprogress.visualPosition * parent.width
                                height: parent.height
                                topLeftRadius: batteryprogress.isFirst ? 16 : 4
                                bottomLeftRadius: batteryprogress.isFirst ? 16 : 4
                                topRightRadius: batteryprogress.isLast ? 16 : 4
                                bottomRightRadius: batteryprogress.isLast ? 16 : 4
                                color: batteryprogress.isCharging ? Colors.md3.primary_container : (root.batteryLevel <= 20 ? "#ffb4ab" : Colors.md3.secondary_container)
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 2

                                Icon {
                                    id: chargingIcon
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: batteryprogress.isCharging
                                    name: "bolt"
                                    filled: true
                                    color: Colors.md3.primary
                                    size: 13
                                }

                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "<b>" + root.batteryText + "</b>"
                                    color: Colors.md3.primary
                                    font.pixelSize: 12
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 80
                                        }
                                    }
                                }
                            }
                        }

                        HoverHandler {
                            id: batteryHover
                        }
                        TapHandler {
                            onTapped: {
                                batteryprogress.visible = false;
                                powerprofilesContainer.visible = true;
                            }
                        }
                    }
                }
            }

            PopupWindow {
                id: playerPopup
                visible: false
                color: "transparent"
                implicitWidth: 320
                implicitHeight: 160
                anchor.window: bar
                anchor.item: trackartContainer
                anchor.rect.x: (trackartContainer.width - implicitWidth) / 2
                anchor.rect.y: trackartContainer.height + 6

                HoverHandler {
                    target: playerPopup.contentItem
                    onHoveredChanged: {
                        bar.playerPopupHovered = hovered;
                        if (hovered)
                            bar.openPlayerPopup();
                        else
                            bar.schedulePlayerPopupClose();
                    }
                }

                Timer {
                    interval: 500
                    running: root.mediaPlayer !== null && root.isPlaying && playerPopup.visible
                    repeat: true
                    onTriggered: {
                        if (root.mediaPlayer)
                            root.position = root.mediaPlayer.position;
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: Colors.md3.surface_container
                    radius: 16

                    Column {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10

                        Row {
                            spacing: 12
                            width: parent.width

                            Item {
                                width: 64
                                height: 64

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 4
                                    color: "transparent"
                                    clip: true
                                    rotation: root.isPlaying ? 180 : 0

                                    Behavior on rotation {
                                        NumberAnimation {
                                            duration: 400
                                        }
                                    }

                                    Timer {
                                        running: root.isPlaying && playerPopup.visible
                                        repeat: true
                                        interval: 400
                                        onTriggered: parent.rotation = (parent.rotation + 10) % 360
                                    }

                                    Image {
                                        id: albumArt
                                        anchors.fill: parent
                                        source: root.artUrl || ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        layer.enabled: true
                                        visible: false
                                    }
                                    Rectangle {
                                        radius: 90
                                        width: 15
                                        height: 15
                                        anchors.centerIn: albumArt
                                        z: 100
                                        color: Colors.md3.surface_container
                                    }
                                    OpacityMask {
                                        anchors.fill: albumArt
                                        source: albumArt
                                        maskSource: Rectangle {
                                            width: 64
                                            height: 64
                                            radius: 90
                                        }
                                    }
                                }
                            }

                            Column {
                                width: parent.width - 76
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
                            progress: root.length > 0 ? Math.max(0, Math.min(1, root.position / root.length)) : 0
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

                                Behavior on radius {
                                    NumberAnimation {
                                        duration: 150
                                    }
                                }
                                HoverHandler {
                                    id: rewindHover
                                }

                                Image {
                                    id: iconImage
                                    anchors.centerIn: parent
                                    source: "./icons/rewind.svg"
                                    sourceSize: Qt.size(24, 24)
                                    layer.enabled: true
                                    visible: false
                                }

                                ColorOverlay {
                                    anchors.fill: iconImage
                                    source: iconImage
                                    color: Colors.md3.primary
                                }

                                TapHandler {
                                    onTapped: {
                                        if (root.mediaPlayer && root.mediaPlayer.canGoPrevious)
                                            root.mediaPlayer.previous();
                                    }
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 30
                                color: Colors.md3.secondary
                                radius: playHover.hovered ? 16 : 4
                                anchors.verticalCenter: parent.verticalCenter

                                Behavior on radius {
                                    NumberAnimation {
                                        duration: 150
                                    }
                                }
                                HoverHandler {
                                    id: playHover
                                }

                                Image {
                                    id: playIcon
                                    anchors.centerIn: parent
                                    source: root.isPlaying ? "./icons/pause.svg" : "./icons/play.svg"
                                    sourceSize: Qt.size(24, 24)
                                    layer.enabled: true
                                    visible: false
                                }

                                ColorOverlay {
                                    anchors.fill: playIcon
                                    source: playIcon
                                    color: Colors.md3.surface_container
                                }

                                TapHandler {
                                    onTapped: {
                                        if (root.mediaPlayer && root.mediaPlayer.canTogglePlaying)
                                            root.mediaPlayer.togglePlaying();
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

                                Behavior on radius {
                                    NumberAnimation {
                                        duration: 150
                                    }
                                }
                                HoverHandler {
                                    id: forwardHover
                                }

                                Image {
                                    id: forwardIcon
                                    anchors.centerIn: parent
                                    source: "./icons/forward.svg"
                                    sourceSize: Qt.size(24, 24)
                                    layer.enabled: true
                                    visible: false
                                }

                                ColorOverlay {
                                    anchors.fill: forwardIcon
                                    source: forwardIcon
                                    color: Colors.md3.primary
                                }

                                TapHandler {
                                    onTapped: {
                                        if (root.mediaPlayer && root.mediaPlayer.canGoNext)
                                            root.mediaPlayer.next();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
