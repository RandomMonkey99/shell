import QtQuick
import QtQuick.Shapes
import "./Colors.qml"
Item {
    id: root
    implicitWidth: 300
    implicitHeight: 20

    // Properties based on M3 Wavy Specs
    property real progress: 0.6          // Value from 0.0 to 1.0
    property color activeColor: Colors.md3.primary // M3 Primary
    property color trackColor: Colors.md3.secondary_container  // M3 Surface Variant / Track
    
    property real trackThickness: 4 
    property real wavelength: 40          // Distance between wave peaks
    property real waveSpeed: 30           // Wave scroll speed in pixels per second
    property real gapSize: 4              // M3 gap between active line & track
    property bool moving: false
    property real amplitude: 3
    property real animatedAmplitude: 0

    Behavior on animatedAmplitude {
        NumberAnimation {
            duration: 300
            easing.type: Easing.InOutCubic
        }
    }

    onMovingChanged: {
        animatedAmplitude = moving ? amplitude : 0
    } 
    // Internal phase variable for continuous scrolling
    property real phase: 0 

    // Animation to continuously scroll the sine wave phase
    NumberAnimation on phase {
        from: 0
        to: root.wavelength
        duration: (root.wavelength / root.waveSpeed) * 1000
        loops: Animation.Infinite
        running: root.moving 
    }

    // 1. Background Track (Static Straight Line)
    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        x: Math.min(root.width, (root.width * root.progress) + root.gapSize)
        width: Math.max(0, root.width - x)
        height: root.trackThickness
        color: root.trackColor
        radius: height / 2 
    }

    // 2. Active Indicator (Wavy Line)
    // Active Indicator
    Shape {
        id: wavyShape
        anchors.fill: parent
        visible: root.progress > 0

        layer.enabled: true
        layer.samples: 8
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.activeColor
            strokeWidth: root.trackThickness
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: generateWavePoints()
        
            }
        }
    }
    // Mathematical generation of Sinusoidal points
    function generateWavePoints() {
        var points = [];
        var activeWidth = (root.width * root.progress) - root.gapSize;
        
        if (activeWidth <= 0) return points;

        var centerY = root.height / 2;
        var step = 2; // Pixel resolution for curve precision

        for (var x = 0; x <= activeWidth; x += step) {
            // Sinusoidal wave formula: y = A * sin(2 * PI * (x + phase) / wavelength)
            var y = centerY + root.animatedAmplitude * Math.sin((2 * Math.PI * (x + root.phase)) / root.wavelength)
            points.push(Qt.point(x, y));
        }

        // Add the precise final point at the exact progress boundary
        var finalY = centerY + root.animatedAmplitude * Math.sin((2 * Math.PI * (activeWidth + root.phase)) / root.wavelength)
        points.push(Qt.point(activeWidth, finalY));

        return points;
    }
}
