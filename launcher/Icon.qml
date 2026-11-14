import QtQuick
import Quickshell
import Qt5Compat.GraphicalEffects

Rectangle {
    id: root

    // Added missing size property
    property int size: 24 
    property string iconSource: ""
    property color iconColor: "white"
    property int iconSize: root.size
    
    // Properly define a callable function type or generic property
    property var action: function() {}

    width: root.size 
    height: root.size 
    color: "transparent" // Added so the rectangle itself isn't a solid default white/black block if unspecified

    Image {
        id: iconImage
        anchors.centerIn: parent
        // Use the property instead of a hardcoded path
        source: "../" + root.iconSource
        sourceSize: Qt.size(root.iconSize, root.iconSize)
        width: root.iconSize
        height: root.iconSize
        visible: false
    }

    ColorOverlay {
        anchors.fill: iconImage
        source: iconImage
        color: root.iconColor 
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            // Added parentheses to execute the function
            if (root.action) {
                root.action()
            }
        }
    }
}
