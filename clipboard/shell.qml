
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Colors.md3.qml"

PanelWindow {
    id: root

    WlrLayershell.namespace: "clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: true

    property var entries: []
    property string searchText: ""
    property string pendingEntry: ""

    Component.onCompleted: {
        listProcess.running = true
    }
    
    focusable: true

    function refresh() {
        if (!listProcess.running)
            listProcess.running = true
    }

    function copyEntry(entry) {
        pendingEntry = entry
        copyProcess.running = true
    }

    function deleteEntry(entry) {
        deleteProcess.entry = entry
        deleteProcess.running = true
    }
    Keys.onEscapePressed: event => {
        Qt.quit()
    }
    // Clipboard history
    Process {
        id: listProcess

        command: ["cliphist", "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                let result = []

                for (let line of text.split("\n")) {
                    if (!line.trim())
                        continue

                    let separator = line.indexOf("\t")
                    if (separator < 0)
                        continue

                    let id = line.substring(0, separator)
                    let preview = line.substring(separator + 1)

                    result.push({
                        id: id,
                        preview: preview,
                        raw: line,
                        isImage: preview.includes("image/")
                    })
                }

                root.entries = result
            }
        }
    }

    // Copy selected entry
    Process {
        id: copyProcess

        command: ["sh", "-c", "cliphist decode | wl-copy"]
        stdinEnabled: true

        onStarted: {
            write(root.pendingEntry + "\n")
            stdinEnabled = false
        }

        onExited: {
            root.refresh()
        }
    }

    // Delete entry
    Process {
        id: deleteProcess

        property string entry: ""

        command: ["cliphist", "delete"]
        stdinEnabled: true

        onStarted: {
            write(entry + "\n")
            stdinEnabled = false
        }

        onExited: {
            root.refresh()
        }
    }

    // Clear history
    Process {
        id: wipeProcess

        command: ["cliphist", "wipe"]

        onExited: root.refresh()
    }

   

    // Main window
    Rectangle {
        id: window

        anchors.centerIn: parent

        width: 520
        height: 620

        radius: 16
        color: Colors.md3.surface_container

        MouseArea {
            anchors.fill: parent
            onClicked: mouse.accepted = true
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 16

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Label {
                    text: "Clipboard"
                    color: Colors.md3.primary
                    font.pixelSize: 24
                    font.weight: Font.Bold

                    Layout.fillWidth: true
                }

                Button {
                    text: "×"
                    onClicked: Qt.quit()
                    background: Rectangle {
                        color: Colors.md3.secondary_container
                        anchors.centerIn: parent
                        radius: 16
                        width: 32
                        height: 32
                        HoverHandler {
                            id: closebuttonhover
                        }
                    }
                    contentItem: Label {
                        text: parent.text
                        color: Colors.md3.on_surface
                        font.pixelSize: 24
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }

            // Clipboard entries
            ListView {
                id: history

                Layout.fillWidth: true
                Layout.fillHeight: true

                clip: true
                spacing: 8

                model: root.entries.filter(entry =>
                    entry.preview.toLowerCase().includes(
                        root.searchText.toLowerCase()
                    )
                )

                ScrollBar.vertical: ScrollBar {}

                delegate: Rectangle {
                    id: item

                    required property var modelData

                    width: history.width
                    height: 76

                    radius: 16
                    color: Colors.md3.surface_container_high

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 42
                            Layout.preferredHeight: 42

                            radius: 12
                            color: Colors.md3.secondaryContainer

                            Label {
                                anchors.centerIn: parent

                                text: item.modelData.isImage ? "▧" : "T"
                                color: Colors.md3.on_surface_variant
                                font.pixelSize: 20
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Label {
                                Layout.fillWidth: true

                                text: item.modelData.preview
                                color: Colors.md3.on_surface_variant

                                font.pixelSize: 13
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.WrapAnywhere
                            }

                        }

                        ToolButton {
                            text: "×"

                            onClicked: root.deleteEntry(
                                item.modelData.id
                            )

                            contentItem: Label {
                                text: parent.text
                                color: Colors.md3.onSurfaceVariant
                                font.pixelSize: 20
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        z: -1

                        onClicked: {
                            root.copyEntry(item.modelData.id)
                            Qt.quit()
                        }
                    }
                }

                Label {
                    anchors.centerIn: parent
                    visible: history.count === 0

                    text: root.searchText.length > 0
                        ? "No matching entries"
                        : "Your clipboard is empty"

                    color: Colors.md3.onSurfaceVariant
                    font.pixelSize: 14
                }
            }
        }
    }
}

