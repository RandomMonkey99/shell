import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import "."

ShellRoot {
    id: root

    property bool active: false
    property string currentMode: "" // "volume", "brightness", "caps"
    property string iconText: ""
    property string labelText: ""
    property real progressValue: 0.0
    property bool showProgress: true
    property int brightness: 0
    property int lastBrightnessPct: -1

    // --- PipeWire Audio Integration ---
    readonly property PwNode sink: Pipewire.defaultAudioSink

    PwObjectTracker {
        objects: [root.sink]
    }

    function updateVolumeDisplay() {
        if (!root.sink || !root.sink.audio) return;

        let muted = root.sink.audio.muted;
        let vol = Math.round(root.sink.audio.volume * 100);
        let currentVal = root.sink.audio.volume;

        if (muted || vol <= 0) {
            root.showOsd("volume", "󰝟", "Muted", 0, true, true);
        } else {
            let icon = vol < 35 ? "󰕿" : (vol < 70 ? "󰖀" : "󰕾");
            root.showOsd("volume", icon, "", currentVal, true, true);
        }
    }

    Connections {
        target: root.sink ? root.sink.audio : null

        function onVolumeChanged() {
            if (root.active && root.currentMode === "volume") {
                root.updateVolumeDisplay();
            }
        }

        function onMutedChanged() {
            if (root.active && root.currentMode === "volume") {
                root.updateVolumeDisplay();
            }
        }
    }

    // --- Brightness Query Process ---
    Process {
        id: brightnessProc
        command: ["brightnessctl", "-m"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                let parts = data.trim().split(",");
                if (parts.length < 4) return;

                let pct = parseInt(parts[3]);
                if (isNaN(pct)) return;

                root.brightness = pct;
                let progress = pct / 100.0;
                let icon = pct < 35 ? "󰃞" : (pct < 70 ? "󰃟" : "󰃠");

                // Only restart hideTimer if brightness actually changed or it's a fresh open
                let brightnessChanged = (pct !== root.lastBrightnessPct);
                root.lastBrightnessPct = pct;

                if (root.active && root.currentMode === "brightness") {
                    root.showOsd("brightness", icon, "", progress, true, brightnessChanged);
                }
            }
        }
    }

    // Polls brightness ONLY when brightness mode is active and OSD is visible
    Timer {
        id: brightnessTimer
        interval: 100
        running: root.active && root.currentMode === "brightness"
        repeat: true
        onTriggered: {
            if (!brightnessProc.running) {
                brightnessProc.running = true;
            }
        }
    }

    // --- Core Timer & Display Controller ---
    Timer {
        id: hideTimer
        interval: 1500
        repeat: false
        onTriggered: {
            root.active = false;
            root.currentMode = "";
            root.lastBrightnessPct = -1;
        }
    }

    function showOsd(mode, icon, label, value, hasBar, resetTimer) {
        root.currentMode = mode;
        root.iconText = icon;
        root.labelText = label;
        root.progressValue = Math.max(0.0, Math.min(1.0, value));
        root.showProgress = hasBar;
        
        root.active = true;
        
        // Only restart the hide countdown if explicitly requested (e.g. key press or value change)
        if (resetTimer) {
            hideTimer.restart();
        }
    }

    // --- Caps Lock Query ---
    Process {
        id: capsLockProc
        command: ["sh", "-c", "cat /sys/class/leds/*capslock*/brightness 2>/dev/null || echo 0"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                let state = parseInt(data.trim()) === 1;
                let icon = state ? "󰪛" : "󰌎";
                let label = state ? "Caps Lock ON" : "Caps Lock OFF";
                root.showOsd("caps", icon, label, 0, false, true);
            }
        }
    }

    // --- IPC Endpoints ---
    IpcHandler {
        target: "osd"
        
        function volume(): void {
            root.updateVolumeDisplay();
        }

        function brightness(): void {
            if (!brightnessProc.running) {
                brightnessProc.running = true;
            }
            let pct = root.brightness;
            let icon = pct < 35 ? "󰃞" : (pct < 70 ? "󰃟" : "󰃠");
            // Force reset timer on explicit IPC keypress invocation
            root.showOsd("brightness", icon, "", pct / 100.0, true, true);
        }
        
        function capsLock(): void {
            if (!capsLockProc.running) {
                capsLockProc.running = true;
            }
        }
    }

    // --- OSD UI Window ---
    PanelWindow {
        id: osdWindow
        visible: root.active

        WlrLayershell.layer: WlrLayershell.Overlay
        WlrLayershell.keyboardFocus: WlrLayershell.None
        exclusionMode: WlrLayershell.Ignore

        anchors {
            bottom: true
        }
        margins {
            bottom: 48
        }

        width: 260
        height: 56
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: Colors.md3.surface_container
            radius: 32

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12

                Text {
                    text: root.iconText
                    color: Colors.md3.primary
                    font.pixelSize: 20
                    font.family: "Symbols Nerd Font"
                }

                // Progress bar container (Active for Volume & Brightness)
                Row {
                    Layout.fillWidth: true
                    visible: root.showProgress

                    Rectangle {
                        width: parent.width * root.progressValue
                        height: 14
                        radius: 90
                        color: Colors.md3.primary
                        border.width: 3
                        border.color: Colors.md3.surface_container
                        
                        Behavior on width {
                            NumberAnimation {
                                duration: 120
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                    Rectangle {
                        visible: root.showProgress
                        height: 14
                        width: parent.width - (parent.width * root.progressValue)
                        radius: 90
                        color: Colors.md3.secondary_container
                        border.width: 3
                        border.color: Colors.md3.surface_container

                        Rectangle {
                            anchors.right: parent.right
                            anchors.rightMargin: 5
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.height - 10
                            height: parent.height - 10
                            radius: 90
                            color: Colors.md3.primary
                        }

                        Behavior on width {
                            NumberAnimation {
                                duration: 120
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                // Text label (Visible ONLY for Caps Lock when showProgress is false)
                Text {
                    visible: !root.showProgress
                    text: root.labelText
                    color: Colors.md3.primary 
                    font.pixelSize: 14
                    font.bold: true
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignLeft
                }
            }
        }
    }
}
