import QtQuick
import "Colors.qml"

Item {
    id: root
    required property string name
    property int size: 26
    property color color: Colors.md3.primary
    property bool filled: true

    implicitWidth: size
    implicitHeight: size

    Text {
        anchors.centerIn: parent
        font.family: "Material Symbols Rounded"
        font.pixelSize: root.size
        font.hintingPreference: Font.PreferNoHinting
        renderType: Text.NativeRendering
        font.variableAxes: ({
            "FILL": root.filled ? 1 : 0,
            "GRAD": 0,
            "opsz": root.size,
            "wght": 400
        })
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: root.name
        color: root.color
    }
}
