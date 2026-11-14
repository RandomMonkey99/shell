
import QtQuick
import QtQuick.Shapes

Shape {
    id: root

    property color fillColor: "darkgray"
    property bool rightSide: false
    property real arcRadius: 120

    ShapePath {
        strokeWidth: 0
        strokeColor: "transparent"
        fillColor: root.fillColor

        startX: root.rightSide ? 0 : root.width
        startY: 0

        PathArc {
            x: root.rightSide ? root.width : 0
            y: root.height

            radiusX: root.arcRadius
            radiusY: root.arcRadius

            direction: PathArc.Counterclockwise
        }
    }
}

