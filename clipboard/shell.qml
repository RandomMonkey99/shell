import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "./components/"
import "Colors.qml"

PanelWindow {
    id: root

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "clipboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    visible: true
    focusable: true
    color: "transparent"

    property string query: ""
    property var rawItems: []
    property bool hadFocus: false

    readonly property int maxCardHeight: 660
    readonly property int minCardHeight: 0
    readonly property int searchHeight: 56
    readonly property int cardPadding: 20
    readonly property int layoutSpacing: 16
    readonly property int delegateHeight: 46
    readonly property int delegateSpacing: 4

    readonly property var filteredItems: {
        const q = root.query.trim().toLowerCase()
        if (q === "")
            return root.rawItems
        return root.rawItems.filter(item => item.text.toLowerCase().includes(q))
    }

    readonly property int desiredListHeight:
        filteredItems.length === 0
        ? delegateHeight
        : filteredItems.length * delegateHeight
            + (filteredItems.length - 1) * delegateSpacing

    function refresh() {
        listProcess.running = true
    }

    function copyItem(id) {
        copyProcess.command = ["sh", "-c", `cliphist decode ${id} | wl-copy`]
        copyProcess.running = true
    }

    function deleteItem(id) {
        deleteProcess.command = ["sh", "-c", `printf "${id}\t" | cliphist delete`]
        deleteProcess.running = true
    }

    function wipeAll() {
        wipeProcess.running = true
    }

    Component.onCompleted: {
        root.refresh()
        search.forceActiveFocus()
    }

    // --- Backend Processes ---
    Process {
        id: listProcess
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n")
                const parsed = []
                for (let line of lines) {
                    if (!line)
                        continue
                    const tabIdx = line.indexOf("\t")
                    if (tabIdx !== -1) {
                        const id = line.substring(0, tabIdx)
                        const preview = line.substring(tabIdx + 1)
                        parsed.push({
                            id: id,
                            text: preview,
                            isImage: preview.startsWith("[[ binary data")
                        })
                    }
                }
                root.rawItems = parsed
                results.currentIndex = root.filteredItems.length > 0 ? 0 : -1
            }
        }
    }

    Process {
        id: copyProcess
        onExited: Qt.quit()
    }

    Process {
        id: deleteProcess
        onExited: root.refresh()
    }

    Process {
        id: wipeProcess
        command: ["cliphist", "wipe"]
        onExited: root.refresh()
    }

    // Click outside closes the clipboard overlay
    MouseArea {
        anchors.fill: parent
        onClicked: Qt.quit()
    }

    // Main card anchored to bottom (matches launcher template)
    FocusScope {
        id: cardScope
        focus: true

        width: Math.min(1200, root.width - 32)
        height: Math.min(
            root.maxCardHeight,
            Math.max(
                root.minCardHeight,
                root.cardPadding * 2
                    + root.searchHeight
                    + root.layoutSpacing
                    + root.desiredListHeight
            )
        )

        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }

        onActiveFocusChanged: {
            if (activeFocus) {
                root.hadFocus = true
            } else if (root.hadFocus) {
                Qt.quit()
            }
        }

        Behavior on height {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            id: card
            anchors.fill: parent

            radius: 28
            bottomLeftRadius: 0
            bottomRightRadius: 0

            color: Colors.md3.surface_container

            MouseArea {
                anchors.fill: parent
                onClicked: mouse.accepted = true
            }

            ColumnLayout {
                anchors {
                    fill: parent
                    margins: root.cardPadding
                }

                spacing: root.layoutSpacing

                ClippingRectangle {
                    id: listClip

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: root.delegateHeight

                    color: "transparent"
                    radius: 16

                    Text {
                        anchors.centerIn: parent
                        visible: results.count === 0
                        text: root.query.trim() !== ""
                            ? "No matching clipboard items"
                            : "Clipboard is empty"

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

                        model: root.filteredItems
                        currentIndex: root.filteredItems.length > 0 ? 0 : -1

                        boundsBehavior: Flickable.StopAtBounds
                        maximumFlickVelocity: 2000
                        flickDeceleration: 1200

                        delegate: Rectangle {
                            id: itemDelegate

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

                                    Text {
                                        anchors.centerIn: parent
                                        text: itemDelegate.modelData.isImage ? "󰋩" : "󰈚"
                                        color: ListView.isCurrentItem
                                            ? Colors.md3.on_secondary_container
                                            : Colors.md3.primary
                                        font.bold: true
                                        font.pixelSize: 22
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Text {
                                        Layout.fillWidth: true
                                        text: itemDelegate.modelData.text.replace(/\n/g, " ")
                                        color: ListView.isCurrentItem
                                            ? Colors.md3.on_secondary_container
                                            : Colors.md3.on_surface
                                        font.pixelSize: 15
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: "#" + itemDelegate.modelData.id
                                        color: ListView.isCurrentItem
                                            ? Colors.md3.on_secondary_container
                                            : Colors.md3.on_surface_variant
                                        font.pixelSize: 13
                                    }
                                }

                                Rectangle {
                                    width: 30
                                    height: 30
                                    radius: 15
                                    color: delHover.hovered
                                        ? Colors.md3.error_container
                                        : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        font.pixelSize: 16
                                        color: delHover.hovered
                                            ? Colors.md3.on_error_container
                                            : Colors.md3.on_surface_variant
                                    }

                                    HoverHandler {
                                        id: delHover
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: mouse => {
                                            mouse.accepted = true
                                            root.deleteItem(itemDelegate.modelData.id)
                                            search.forceActiveFocus()
                                        }
                                    }
                                }
                            }

                            HoverHandler {
                                onHoveredChanged: {
                                    if (hovered)
                                        results.currentIndex = itemDelegate.index
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    results.currentIndex = itemDelegate.index
                                    root.copyItem(itemDelegate.modelData.id)
                                }
                            }
                        }
                    }
                }

                TextField {
                    id: search

                    Layout.fillWidth: true
                    Layout.preferredHeight: root.searchHeight

                    placeholderText: "Search clipboard history..."
                    placeholderTextColor: Colors.md3.on_surface_variant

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
                            root.filteredItems.length > 0 ? 0 : -1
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
                        if (results.currentIndex >= 0 && results.currentIndex < root.filteredItems.length)
                            root.copyItem(root.filteredItems[results.currentIndex].id)
                        event.accepted = true
                    }

                    Keys.onEnterPressed: event => {
                        if (results.currentIndex >= 0 && results.currentIndex < root.filteredItems.length)
                            root.copyItem(root.filteredItems[results.currentIndex].id)
                        event.accepted = true
                    }
                }
            }
        }
    }
}                 
