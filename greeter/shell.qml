
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Services.Greetd

ShellRoot {
    property string username: "rm99"
    property string password: ""
    property string message: ""

    Connections {
        target: Greetd

        function onAuthMessage(msg, error, responseRequired, echoResponse) {
            message = msg

            if (responseRequired) {
                Greetd.respond(password)
                password = ""
            }
        }

        function onAuthFailure(msg) {
            message = msg
        }

        function onReadyToLaunch() {
            // Change this to your session startup command.
            Greetd.launch(["Hyprland"])
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#151515"

        Column {
            anchors.centerIn: parent
            spacing: 16

            TextField {
                placeholderText: "Username"
                text: username
                onTextChanged: username = text
            }

            TextField {
                placeholderText: "Password"
                echoMode: TextInput.Password
                onTextChanged: password = text

                onAccepted: Greetd.createSession(username)
            }

            Button {
                text: "Login"
                onClicked: Greetd.createSession(username)
            }

            Label {
                text: message
            }
        }
    }
}

