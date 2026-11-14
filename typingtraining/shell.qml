// qmllint disable import
import "./Colors.qml"
import QtQuick
import QtQuick.Controls.Fusion
import QtQuick.Layouts

Rectangle {
    id: root
    color: Colors.md3.background
    focus: true

    property var currentWords: ["loading", "words", "please", "wait"]
    property int wordIndex: 0
    property string currentInput: ""
    property bool testStarted: false
    property bool testFinished: false
    property int timeRemaining: 30
    property int correctChars: 0
    property real wpm: 0

    function initTest() {
        testStarted = false;
        testFinished = false;
        timeRemaining = 30;
        correctChars = 0;
        wpm = 0;
        timer.stop();

        var xhr = new XMLHttpRequest();
        xhr.open("GET", "https://raw.githubusercontent.com/first20hours/google-10000-english/master/google-10000-english-no-swears.txt");
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE) {
                if (xhr.status === 200) {
                    var lines = xhr.responseText.split("\n");
                    var filtered = lines.filter(function(w) { 
                        let trimmed = w.trim();
                        return trimmed.length >= 2 && trimmed.length <= 7; 
                    });
                    let shuffled = filtered.sort(() => 0.5 - Math.random());
                    currentWords = shuffled.slice(0, 40);
                } else {
                    currentWords = ["quickshell", "material", "design", "wayland", "hyprland", "keyboard", "developer", "typing", "speed", "test", "window", "rectangle", "fluid", "animation", "component"];
                }
                wordIndex = 0;
                currentInput = "";
                root.forceActiveFocus();
            }
        }
        xhr.send();
    }

    Component.onCompleted: initTest()

    Timer {
        id: timer
        interval: 1000
        repeat: true
        onTriggered: {
            if (timeRemaining > 0) {
                timeRemaining--;
                let minutes = (30 - timeRemaining) / 60;
                if (minutes > 0) {
                    wpm = Math.round((correctChars / 5) / minutes);
                }
            } else {
                stop();
                testFinished = true;
            }
        }
    }

    Keys.onPressed: (event) => {
        if (testFinished) {
            if (event.key === Qt.Key_R || event.key === Qt.Key_Return || event.key === Qt.Key_Space) {
                initTest();
            }
            return;
        }

        if (!testStarted) {
            testStarted = true;
            timer.start();
        }

        if (event.key === Qt.Key_Backspace) {
            if (currentInput.length > 0) {
                currentInput = currentInput.slice(0, -1);
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Space) {
            let targetWord = currentWords[wordIndex];
            if (currentInput === targetWord) {
                correctChars += targetWord.length + 1;
            }
            
            wordIndex++;
            currentInput = "";

            if (wordIndex >= currentWords.length) {
                timer.stop();
                testFinished = true;
            }
            event.accepted = true;
            return;
        }

        if (event.text.length > 0 && event.text !== " ") {
            currentInput += event.text;
            let targetWord = currentWords[wordIndex];
            if (targetWord && targetWord.startsWith(currentInput)) {
                correctChars++;
            }
            event.accepted = true;
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width * 0.75
        spacing: 30

        // Header Stats
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 60

            Text {
                text: "wpm: " + root.wpm
                font.pointSize: 24
                font.bold: true
                color: Colors.md3.primary
            }
            Text {
                text: "time: " + root.timeRemaining
                font.pointSize: 24
                font.bold: true
                color: Colors.md3.secondary
            }
        }

        // Typing Box Container
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 200
            color: Colors.md3.surface_container_highest
            radius: 24
            border.color: root.focus ? Colors.md3.primary : "transparent"
            border.width: 2

            MouseArea {
                anchors.fill: parent
                onClicked: root.forceActiveFocus()
            }

            Flow {
                id: wordFlow
                anchors.centerIn: parent
                width: parent.width - 60
                spacing: 14
                opacity: root.testFinished ? 0.2 : 1.0

                Repeater {
                    model: root.currentWords

                    delegate: Item {
                        id: wordWrapper
                        required property int index
                        required property string modelData

                        property int wIndex: index
                        property string targetWord: modelData
                        property bool isCurrentWord: wIndex === root.wordIndex
                        property bool isPastWord: wIndex < root.wordIndex

                        // Set item dimensions dynamically based on inner content width
                        width: rowLayout.width
                        height: rowLayout.height

                        Row {
                            id: rowLayout
                            spacing: 0

                            Repeater {
                                // Display all target characters + extra characters if typed longer
                                model: Math.max(targetWord.length, isCurrentWord ? root.currentInput.length : 0)

                                delegate: Text {
                                    id: charItem
                                    required property int index
                                    
                                    property string targetChar: index < targetWord.length ? targetWord[index] : ""
                                    property string typedChar: (isCurrentWord && index < root.currentInput.length) ? root.currentInput[index] : ""

                                    text: targetChar !== "" ? targetChar : typedChar
                                    font.pointSize: 22
                                    font.family: "Monospace"
                                    font.bold: true

                                    color: {
                                        if (wordWrapper.isPastWord) {
                                            return Colors.md3.on_surface;
                                        } else if (wordWrapper.isCurrentWord) {
                                            if (index < root.currentInput.length) {
                                                return root.currentInput[index] === targetChar ? Colors.md3.primary : Colors.md3.error;
                                            }
                                            return Colors.md3.on_surface_variant;
                                        } else {
                                            return Colors.md3.on_surface_variant;
                                        }
                                    }
                                }
                            }
                        }

                        // Cursor Indicator
                        Rectangle {
                            id: caret
                            width: 3
                            height: 26
                            color: Colors.md3.primary
                            visible: wordWrapper.isCurrentWord && !root.testFinished
                            anchors.verticalCenter: rowLayout.verticalCenter

                            // Calculate position based on typed length
                            x: {
                                if (!wordWrapper.isCurrentWord) return 0;
                                let pos = 0;
                                for (let i = 0; i < root.currentInput.length; i++) {
                                    if (i < rowLayout.children.length - 1) {
                                        pos += rowLayout.children[i].width;
                                    }
                                }
                                return pos;
                            }

                            // Pulsing animation like Monkeytype
                            SequentialAnimation {
                                running: caret.visible
                                loops: Animation.Infinite
                                NumberAnimation { target: caret; property: "opacity"; to: 0.2; duration: 450 }
                                NumberAnimation { target: caret; property: "opacity"; to: 1.0; duration: 450 }
                            }
                        }
                    }
                }
            }

            // Results Overlay
            Text {
                anchors.centerIn: parent
                text: "Test Finished!\n" + root.wpm + " WPM\n\nPress Space or R to restart"
                horizontalAlignment: Text.AlignHCenter
                font.pointSize: 22
                font.bold: true
                color: Colors.md3.primary
                visible: root.testFinished
            }
        }
    }
}                                       
