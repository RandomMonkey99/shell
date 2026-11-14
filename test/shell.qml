import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "./Progress.qml"

ShellRoot {
    FloatingWindow {
        id: testWindow
        Progress {
            
        }
        implicitWidth: 400
        implicitHeight: 180
        color: "#202024"

    }
}
