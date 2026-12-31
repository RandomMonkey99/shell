import "components/"
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: shell

    property real gridSize: 20
    property bool isDragging: false
    property bool needsFocus: false
    property list<Item> draggables: []

    FileView {
        id: layoutStore
        path: Quickshell.statePath("widget-positions.json")
        blockLoading: true

        onLoaded: {
            shell.applySavedPositions()
        }

        JsonAdapter {
            id: adapter
            property var positions: ({})
        }
    }

    function snapValue(value) {
        if (!shell.gridSize || shell.gridSize <= 0) {
            return value;
        }
        return Math.round(value / shell.gridSize) * shell.gridSize;
    }

    function getSavedPos(key, fallbackX, fallbackY) {
        const entry = adapter.positions[key];
        if (entry && typeof entry.x === "number" && typeof entry.y === "number") {
            return {
                x: snapValue(entry.x),
                y: snapValue(entry.y)
            };
        }
        return {
            x: snapValue(fallbackX),
            y: snapValue(fallbackY)
        };
    }

    function savePos(key, posX, posY) {
        const next = Object.assign({}, adapter.positions);
        next[key] = {
            x: snapValue(posX),
            y: snapValue(posY)
        };
        adapter.positions = next;
        layoutStore.writeAdapter();
    }

    function applySavedPositions() {
        for (let i = 0; i < draggables.length; i++) {
            const item = draggables[i];
            if (item && item.saveKey) {
                const pos = getSavedPos(item.saveKey, item.defaultX, item.defaultY);
                item.x = pos.x;
                item.y = pos.y;
            }
        }
    }

    PanelWindow {
        id: desktopWin
        anchors.top: true
        anchors.bottom: true
        anchors.right: true
        anchors.left: true
        color: "transparent"

        // Raise layer and grab keyboard only while an input field asks for focus
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: shell.needsFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

        // Background click catcher to release focus when clicking empty desktop space
        MouseArea {
            anchors.fill: parent
            enabled: shell.needsFocus
            onPressed: {
                shell.needsFocus = false;
            }
        }

        Canvas {
            id: gridOverlay
            anchors.fill: parent
            visible: shell.isDragging
            opacity: 0.22

            property real step: shell.gridSize > 0 ? shell.gridSize : 20
            property color lineColor: Colors.md3.on_surface

            onVisibleChanged: {
                if (visible) {
                    requestPaint();
                }
            }

            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onStepChanged: requestPaint()
            onLineColorChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();

                if (step <= 1) {
                    return;
                }

                ctx.strokeStyle = lineColor;
                ctx.lineWidth = 1;
                ctx.beginPath();

                for (let x = 0; x <= width; x += step) {
                    const alignedX = Math.round(x) + 0.5;
                    ctx.moveTo(alignedX, 0);
                    ctx.lineTo(alignedX, height);
                }

                for (let y = 0; y <= height; y += step) {
                    const alignedY = Math.round(y) + 0.5;
                    ctx.moveTo(0, alignedY);
                    ctx.lineTo(width, alignedY);
                }

                ctx.stroke();
            }
        }

        Draggable {
            saveKey: "clock"
            defaultX: 70
            defaultY: 90
            gridSize: shell.gridSize
            Component.onCompleted: shell.draggables.push(this)

            Clock {}
        }

        Draggable {
            saveKey: "todo"
            defaultX: 300
            defaultY: 90
            gridSize: shell.gridSize
            Component.onCompleted: shell.draggables.push(this)

            Todo {
                title: "Tasks"
                storeKey: "main"
            }
        }
        Draggable {
            saveKey: "system_monitor"
            defaultX: 70
            defaultY: 320
            gridSize: shell.gridSize
            Component.onCompleted: shell.draggables.push(this)

            SystemMonitor {
                title: "System"
                diskPath: "/"
            }
        }
    }
}
