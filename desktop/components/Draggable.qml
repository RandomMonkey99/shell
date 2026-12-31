import QtQuick

Item {
    id: root

    required property string saveKey
    property real defaultX: 0
    property real defaultY: 0
    property real gridSize: 20

    default property alias content: inner.data

    signal dropped(string key, real posX, real posY)

    function snapToGrid(value) {
        if (!gridSize || gridSize <= 0) {
            return value;
        }
        return Math.round(value / gridSize) * gridSize;
    }

    function setDragging(active) {
        if (typeof shell !== "undefined") {
            shell.isDragging = active;
        }
    }

    x: snapToGrid(defaultX)
    y: snapToGrid(defaultY)
    width: inner.childrenRect.width > 0 ? inner.childrenRect.width : inner.implicitWidth
    height: inner.childrenRect.height > 0 ? inner.childrenRect.height : inner.implicitHeight

    MouseArea {
        id: dragArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        drag.target: root
        drag.minimumX: 0
        drag.maximumX: parent.parent ? Math.max(0, parent.parent.width - root.width) : 0
        drag.minimumY: 0
        drag.maximumY: parent.parent ? Math.max(0, parent.parent.height - root.height) : 0

        onPositionChanged: {
            if (drag.active && typeof shell !== "undefined" && !shell.isDragging) {
                root.setDragging(true);
            }
        }

        onCanceled: {
            root.setDragging(false);
        }

        onReleased: {
            root.setDragging(false);

            const maxX = parent.parent ? Math.max(0, parent.parent.width - root.width) : root.x;
            const maxY = parent.parent ? Math.max(0, parent.parent.height - root.height) : root.y;
            root.x = Math.min(maxX, Math.max(0, root.snapToGrid(root.x)));
            root.y = Math.min(maxY, Math.max(0, root.snapToGrid(root.y)));

            root.dropped(root.saveKey, root.x, root.y);
            if (typeof shell !== "undefined" && shell.savePos) {
                shell.savePos(root.saveKey, root.x, root.y);
            }
        }
    }

    Item {
        id: inner
        anchors.fill: parent
        implicitWidth: childrenRect.width
        implicitHeight: childrenRect.height
    }
}
