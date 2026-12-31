import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "Colors.qml"

Rectangle {
    id: todoRoot

    property string title: "Todo"
    property string storeKey: "default"

    implicitWidth: 280
    implicitHeight: 340
    radius: 24
    color: Colors.md3.surface_container

    ListModel {
        id: todoModel
    }

    FileView {
        id: todoStore
        path: Quickshell.statePath("todos-" + todoRoot.storeKey + ".json")
        blockLoading: true

        onLoaded: {
            todoModel.clear();
            const saved = adapter.items || [];
            for (let i = 0; i < saved.length; i++) {
                todoModel.append({
                    label: saved[i].label ? String(saved[i].label) : "",
                    done: Boolean(saved[i].done),
                    editing: false
                });
            }
        }

        JsonAdapter {
            id: adapter
            property var items: []
        }
    }

    function persistTodos() {
        const snapshot = [];
        for (let i = 0; i < todoModel.count; i++) {
            const item = todoModel.get(i);
            snapshot.push({
                label: item.label,
                done: item.done
            });
        }
        adapter.items = snapshot;
        todoStore.writeAdapter();
    }

    function requestKeyboard() {
        if (typeof shell !== "undefined") {
            shell.needsFocus = true;
        }
    }

    function releaseKeyboard() {
        if (typeof shell !== "undefined") {
            shell.needsFocus = false;
        }
    }

    function addTodo() {
        const text = inputField.text.trim();
        if (text.length === 0) {
            return;
        }
        todoModel.append({
            label: text,
            done: false,
            editing: false
        });
        inputField.text = "";
        persistTodos();
    }

    function toggleTodo(index) {
        if (index < 0 || index >= todoModel.count) {
            return;
        }
        const current = todoModel.get(index).done;
        todoModel.setProperty(index, "done", !current);
        persistTodos();
    }

    function setEditing(index, isEditing) {
        if (index < 0 || index >= todoModel.count) {
            return;
        }
        todoModel.setProperty(index, "editing", isEditing);
    }

    function renameTodo(index, rawText) {
        if (index < 0 || index >= todoModel.count) {
            return;
        }
        const trimmed = rawText.trim();
        if (trimmed.length > 0) {
            todoModel.setProperty(index, "label", trimmed);
            persistTodos();
        }
        todoModel.setProperty(index, "editing", false);
        releaseKeyboard();
    }

    function removeTodo(index) {
        if (index < 0 || index >= todoModel.count) {
            return;
        }
        todoModel.remove(index);
        persistTodos();
    }

    function clearCompleted() {
        for (let i = todoModel.count - 1; i >= 0; i--) {
            if (todoModel.get(i).done) {
                todoModel.remove(i);
            }
        }
        persistTodos();
    }

    readonly property int remainingCount: {
        let count = 0;
        for (let i = 0; i < todoModel.count; i++) {
            if (!todoModel.get(i).done) {
                count++;
            }
        }
        return count;
    }

    readonly property bool hasCompleted: {
        for (let i = 0; i < todoModel.count; i++) {
            if (todoModel.get(i).done) {
                return true;
            }
        }
        return false;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: todoRoot.title
                color: Colors.md3.primary
                font.pixelSize: 17
                font.bold: true
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Text {
                text: todoRoot.remainingCount + " left"
                color: Colors.md3.on_surface_variant
                font.pixelSize: 12
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // M3 Expressive text field with leading icon
            TextField {
                id: inputField
                Layout.fillWidth: true
                placeholderText: "New task..."
                activeFocusOnPress: true
                color: Colors.md3.on_surface
                placeholderTextColor: Colors.md3.on_surface_variant
                selectedTextColor: Colors.md3.on_primary
                selectionColor: Colors.md3.primary
                font.pixelSize: 14
                leftPadding: 40
                rightPadding: 14
                topPadding: 12
                bottomPadding: 12

                // Leading icon inside the field
                Canvas {
                    id: fieldIcon
                    width: 18
                    height: 18
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter

                    readonly property color iconColor: inputField.activeFocus
                        ? Colors.md3.primary
                        : Colors.md3.on_surface_variant

                    onIconColorChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.strokeStyle = iconColor;
                        ctx.lineWidth = 2;
                        ctx.lineCap = "round";

                        // Plus icon centered in 18x18 box
                        ctx.beginPath();
                        ctx.moveTo(width * 0.5, height * 0.22);
                        ctx.lineTo(width * 0.5, height * 0.78);
                        ctx.moveTo(width * 0.22, height * 0.5);
                        ctx.lineTo(width * 0.78, height * 0.5);
                        ctx.stroke();
                    }
                }

                onActiveFocusChanged: {
                    if (activeFocus) {
                        todoRoot.requestKeyboard();
                    }
                }

                TapHandler {
                    onTapped: {
                        todoRoot.requestKeyboard();
                        inputField.forceActiveFocus();
                    }
                }

                onAccepted: {
                    todoRoot.addTodo();
                }

                Keys.onEscapePressed: (event) => {
                    inputField.focus = false;
                    todoRoot.releaseKeyboard();
                    event.accepted = true;
                }

                background: Rectangle {
                    radius: 16
                    color: Colors.md3.surface_container_high
                    border.width: inputField.activeFocus ? 2 : 1
                    border.color: inputField.activeFocus ? Colors.md3.primary : Colors.md3.outline_variant

                    Behavior on border.width {
                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: 150 }
                    }
                }
            }

            Button {
                id: addButton
                text: "+"
                implicitWidth: 42
                implicitHeight: 42
                padding: 0
                onClicked: todoRoot.addTodo()

                scale: addButton.down ? 0.92 : 1.0
                Behavior on scale {
                    SpringAnimation {
                        spring: 4.0
                        damping: 0.45
                    }
                }

                background: Rectangle {
                    radius: 16
                    color: addButton.down ? Colors.md3.primary_container : Colors.md3.primary
                }

                contentItem: Text {
                    text: addButton.text
                    color: addButton.down ? Colors.md3.on_surface : Colors.md3.on_primary
                    font.pixelSize: 20
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        ListView {
            id: taskList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: todoModel

            delegate: Rectangle {
                width: taskList.width
                height: 40
                radius: 14
                color: Colors.md3.surface_container_high

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 10

                    Rectangle {
                        id: expressiveCheckbox
                        width: 20
                        height: 20
                        radius: model.done ? 6 : 4
                        color: model.done ? Colors.md3.primary : "transparent"
                        border.width: model.done ? 0 : 2
                        border.color: model.done ? Colors.md3.primary : Colors.md3.on_surface_variant

                        scale: checkArea.pressed ? 0.86 : 1.0
                        Behavior on scale {
                            SpringAnimation {
                                spring: 4.5
                                damping: 0.42
                            }
                        }
                        Behavior on radius {
                            NumberAnimation { duration: 180; easing.type: Easing.OutBack }
                        }
                        Behavior on color {
                            ColorAnimation { duration: 150 }
                        }

                        Canvas {
                            id: tickCanvas
                            anchors.fill: parent
                            visible: model.done

                            onVisibleChanged: {
                                if (visible) {
                                    requestPaint();
                                }
                            }

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.strokeStyle = Colors.md3.on_primary;
                                ctx.lineWidth = 2.2;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.beginPath();
                                ctx.moveTo(width * 0.24, height * 0.52);
                                ctx.lineTo(width * 0.43, height * 0.72);
                                ctx.lineTo(width * 0.78, height * 0.28);
                                ctx.stroke();
                            }
                        }

                        MouseArea {
                            id: checkArea
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: todoRoot.toggleTodo(index)
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        height: parent.height

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: !model.editing
                            text: model.label
                            color: model.done ? Colors.md3.on_surface_variant : Colors.md3.on_surface
                            font.pixelSize: 13
                            font.strikeout: model.done
                            elide: Text.ElideRight

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: todoRoot.toggleTodo(index)
                                onDoubleClicked: {
                                    todoRoot.requestKeyboard();
                                    todoRoot.setEditing(index, true);
                                    editInput.text = model.label;
                                    editInput.forceActiveFocus();
                                    editInput.selectAll();
                                }
                            }
                        }

                        TextInput {
                            id: editInput
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: model.editing
                            enabled: model.editing
                            activeFocusOnPress: true
                            color: Colors.md3.on_surface
                            selectedTextColor: Colors.md3.on_primary
                            selectionColor: Colors.md3.primary
                            font.pixelSize: 13

                            property bool canceled: false

                            onVisibleChanged: {
                                if (visible) {
                                    canceled = false;
                                    text = model.label;
                                    todoRoot.requestKeyboard();
                                    forceActiveFocus();
                                    selectAll();
                                }
                            }

                            onAccepted: {
                                todoRoot.renameTodo(index, text);
                            }

                            onEditingFinished: {
                                if (!canceled && visible) {
                                    todoRoot.renameTodo(index, text);
                                }
                            }

                            Keys.onEscapePressed: (event) => {
                                canceled = true;
                                text = model.label;
                                todoRoot.setEditing(index, false);
                                todoRoot.releaseKeyboard();
                                event.accepted = true;
                            }
                        }
                    }

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 8
                        color: removeMouse.containsMouse ? Colors.md3.surface_container : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "󰩺"
                            color: removeMouse.containsMouse ? Colors.md3.error : Colors.md3.on_surface_variant
                            font.pixelSize: 15
                        }

                        MouseArea {
                            id: removeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: todoRoot.removeTodo(index)
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: todoRoot.hasCompleted

            Item {
                Layout.fillWidth: true
            }

            Button {
                id: clearDoneButton
                text: "Clear completed"
                padding: 4
                onClicked: todoRoot.clearCompleted()

                background: Rectangle {
                    color: "transparent"
                }

                contentItem: Text {
                    text: clearDoneButton.text
                    color: clearDoneButton.hovered ? Colors.md3.primary : Colors.md3.on_surface_variant
                    font.pixelSize: 11
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
