import Quickshell
import QtQuick
import QtQuick.Layouts
import "." // Adjust if your Colors singleton is located in a subfolder

FloatingWindow {
    id: root
    visible: true
    width: 280
    // Adjust height dynamically or let it shrink when keypad is hidden
    height: keypadVisible ? 380 : 130
    color: Colors.md3.surface_container
    title: "Quickshell Calculator"

    property string displayValue: "0"
    property bool keypadVisible: true

    // Ensure the window can receive keyboard focus
    onVisibleChanged: if (visible)
        keyboardFocus.forceActiveFocus()

    function handleButton(text) {
        if (text === "C") {
            displayValue = "0";
        } else if (text === "=") {
            try {
                let sanitized = displayValue.replace(/×/g, "*").replace(/÷/g, "/");
                let result = eval(sanitized);
                displayValue = Number.isFinite(result) ? result.toString() : "Error";
            } catch (e) {
                displayValue = "Error";
            }
        } else {
            if (displayValue === "0" || displayValue === "Error") {
                displayValue = text;
            } else {
                displayValue += text;
            }
        }
    }

    // Invisible focus handler to capture global keyboard strokes
    Item {
        id: keyboardFocus
        anchors.fill: parent
        focus: true

        // Click anywhere on the calculator window to regain keyboard focus
        MouseArea {
            anchors.fill: parent
            onClicked: keyboardFocus.forceActiveFocus()
        }

        Keys.onPressed: function (event) {
            // Hide buttons as soon as any typing begins
            keypadVisible = false;

            if (event.text >= "0" && event.text <= "9" || event.text === ".") {
                root.handleButton(event.text);
                event.accepted = true;
            } else if (event.text === "+" || event.text === "-" || event.text === "*") {
                root.handleButton(event.text);
                event.accepted = true;
            } else if (event.text === "/") {
                root.handleButton("÷");
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.text === "=") {
                root.handleButton("=");
                event.accepted = true;
            } else if (event.key === Qt.Key_Backspace) {
                if (displayValue.length > 1) {
                    displayValue = displayValue.slice(0, -1);
                } else {
                    displayValue = "0";
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape || event.text.toLowerCase() === "c") {
                root.handleButton("C");
                // Optional: bring back the buttons when clearing via ESC/C
                keypadVisible = true;
                event.accepted = true;
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8
        z: 2 // Keep layout above the focus item

        // Calculator Screen Display
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            color: Colors.md3.surface_container_high
            radius: 12

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: 12
                text: root.displayValue
                color: Colors.md3.on_surface
                font.pixelSize: 24
                font.bold: true
                elide: Text.ElideLeft
                maximumLineCount: 1
            }

            // Small indicator letting you know you're in keyboard mode
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                text: root.keypadVisible ? "" : "⌨️ (Press Esc to show keypad)"
                color: Colors.md3.on_surface_variant
                font.pixelSize: 10
            }
        }

        // Keypad Grid (hides when typing starts)
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 4
            rows: 4
            columnSpacing: 6
            rowSpacing: 6
            visible: root.keypadVisible

            // Row 1
            CalculatorButton {
                text: "7"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "8"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "9"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "÷"
                bgColor: Colors.md3.secondary_container
                fgColor: Colors.md3.on_secondary_container
                onButtonClicked: root.handleButton(text)
            }

            // Row 2
            CalculatorButton {
                text: "4"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "5"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "6"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "×"
                bgColor: Colors.md3.secondary_container
                fgColor: Colors.md3.on_secondary_container
                onButtonClicked: root.handleButton(text)
            }

            // Row 3
            CalculatorButton {
                text: "1"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "2"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "3"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "-"
                bgColor: Colors.md3.secondary_container
                fgColor: Colors.md3.on_secondary_container
                onButtonClicked: root.handleButton(text)
            }

            // Row 4
            CalculatorButton {
                text: "C"
                bgColor: Colors.md3.error_container
                fgColor: Colors.md3.on_error_container
                onButtonClicked: {
                    root.handleButton(text);
                    root.keypadVisible = true;
                }
            }
            CalculatorButton {
                text: "0"
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "="
                bgColor: Colors.md3.primary
                fgColor: Colors.md3.on_primary
                onButtonClicked: root.handleButton(text)
            }
            CalculatorButton {
                text: "+"
                bgColor: Colors.md3.secondary_container
                fgColor: Colors.md3.on_secondary_container
                onButtonClicked: root.handleButton(text)
            }
        }
    }

    component CalculatorButton: Rectangle {
        id: btn
        property string text: ""
        property color bgColor: Colors.md3.surface_container_high
        property color fgColor: Colors.md3.on_surface

        signal buttonClicked(string text)

        Layout.fillWidth: true
        Layout.fillHeight: true
        color: mouseArea.containsMouse ? Qt.lighter(btn.bgColor, 1.15) : btn.bgColor
        radius: 12

        Text {
            anchors.centerIn: parent
            text: btn.text
            color: btn.fgColor
            font.pixelSize: 16
            font.bold: true
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: btn.buttonClicked(btn.text)
        }
    }
}
