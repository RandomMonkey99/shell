import QtQuick
import M3Shapes
import "Colors.qml"

Item {
    id: root

    // Size & hand options
    property real size: 180
    property bool showSeconds: true
    property bool smoothSeconds: true
    property bool showTicks: false
    property bool showCenterCap: false

    // Material 3 shape hooks
    property real faceCornerRadius: (typeof M3Shapes !== "undefined" && M3Shapes.full !== undefined) ? M3Shapes.full : width / 2
    property real capCornerRadius: (typeof M3Shapes !== "undefined" && M3Shapes.full !== undefined) ? M3Shapes.full : width / 2

    // MD3 color hooks
    readonly property color colSurfaceContainer: Colors.md3.surface_container
    readonly property color colSurfaceContainerHigh: Colors.md3.surface_container_high
    readonly property color colOutlineVariant: Colors.md3.outline_variant
    readonly property color colOnSurface: Colors.md3.on_surface
    readonly property color colOnSurfaceVariant: Colors.md3.on_surface_variant
    readonly property color colPrimary: Colors.md3.primary
    readonly property color colOnPrimary: Colors.md3.on_primary
    readonly property color colTertiary: Colors.md3.tertiary

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    // Live time state
    property real hoursAngle: 0
    property real minutesAngle: 0
    property real secondsAngle: 0

    function updateClock() {
        const now = new Date();
        const ms = now.getMilliseconds();
        const sec = now.getSeconds() + (smoothSeconds ? ms / 1000.0 : 0);
        const min = now.getMinutes() + sec / 60.0;
        const hr = (now.getHours() % 12) + min / 60.0;

        secondsAngle = sec * 6.0;
        minutesAngle = min * 6.0;
        hoursAngle = hr * 30.0;
    }

    Component.onCompleted: updateClock()

    Timer {
        interval: root.smoothSeconds ? 33 : 500
        running: true
        repeat: true
        onTriggered: root.updateClock()
    }

    // MD3 Clock Face
    MaterialShape {
        id: face
        anchors.fill: parent
        color: root.colSurfaceContainer
        shape: "Cookie9Sided"
    }

    // Hour & Minute Ticks
    Repeater {
        model: root.showTicks ? 60 : 0

        Item {
            readonly property bool isHourTick: (index % 5) === 0
            width: root.size
            height: root.size
            anchors.centerIn: parent
            rotation: index * 6

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: root.size * 0.055
                width: isHourTick ? Math.max(2.5, root.size * 0.022) : Math.max(1.2, root.size * 0.009)
                height: isHourTick ? root.size * 0.085 : root.size * 0.04
                radius: width / 2
                color: isHourTick ? root.colOnSurface : root.colOnSurfaceVariant
                opacity: isHourTick ? 0.95 : 0.55
            }
        }
    }

    // Hour Hand (Primary)
    Item {
        anchors.fill: parent
        rotation: root.hoursAngle

        Rectangle {
            width: Math.max(4, root.size * 0.036)
            height: root.size * 0.27
            radius: width / 2
            color: root.colPrimary
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.size * 0.5 - height + root.size * 0.03
        }
    }

    // Minute Hand (On-Surface / High Contrast)
    Item {
        anchors.fill: parent
        rotation: root.minutesAngle

        Rectangle {
            width: Math.max(3, root.size * 0.026)
            height: root.size * 0.37
            radius: width / 2
            color: "transparent"
            border.color: Colors.md3.primary
            border.width: 2
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.size * 0.5 - height + root.size * 0.035
        }
    }

    // Second Hand (Tertiary Accent)
    Item {
        visible: root.showSeconds
        anchors.fill: parent
        rotation: root.secondsAngle

        Rectangle {
            width: Math.max(1.5, root.size * 0.011)
            height: root.size * 0.44
            radius: width / 2
            color: Colors.md3.secondary
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.size * 0.5 - height + root.size * 0.06
        }
    }

    // Center Pivot Cap
    Rectangle {
        visible: root.showCenterCap
        width: Math.max(10, root.size * 0.075)
        height: width
        radius: root.capCornerRadius
        anchors.centerIn: parent
        color: root.colPrimary
        border.width: Math.max(1.5, root.size * 0.012)
        border.color: root.colOnPrimary
    }
}
