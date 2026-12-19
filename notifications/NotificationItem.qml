import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "Colors.qml"

Rectangle {
    id: root

    required property var notification
    signal dismissed(int id)

    property bool entered: false
    property bool hovering: false

    readonly property color surface: Colors.md3.surface_container_high
    readonly property color foreground: Colors.md3.on_surface
    readonly property color accent: Colors.md3.primary

    property int timeout: notification.expireTimeout > 0
        ? notification.expireTimeout * 1000
        : 5000

    width: 380
    implicitHeight: cardContent.implicitHeight + 28

    radius: 16 
    color: Colors.md3.surface_container_high
    scale: 1
    clip: true

    Component.onCompleted: Qt.callLater(() => {
        entered = true
    })

    HoverHandler {
        onHoveredChanged: root.hovering = hovered
    }

    Timer {
        id: dismissTimer

        interval: root.timeout
        running: !root.hovering
            && root.notification.expireTimeout !== 0
        repeat: false

        onTriggered: root.notification.expire()
    }

    Connections {
        target: root.notification

        function onClosed() {
            root.dismissed(root.notification.id)
        }
    }

    ColumnLayout {
        id: cardContent

        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // HEADER: icon and application name
        RowLayout {
            Layout.fillWidth: true
            spacing: 9

            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36

                radius: 11
                color: "transparent"
                clip: true

                Image {
                    id: appIcon

                    anchors.fill: parent
                    anchors.margins: 5

                    source: {
                        const icon = root.notification.appIcon

                        if (!icon || icon.length === 0)
                            return ""

                        if (icon.startsWith("file://")
                            || icon.startsWith("image://")
                            || icon.startsWith("qrc:/")
                            || icon.startsWith("/")) {
                            return icon
                        }

                        if (icon.includes("://"))
                            return icon

                        return "image://icon/" + icon
                    }

                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    cache: true
                    visible: status === Image.Ready

                    onStatusChanged: {
                        if (status === Image.Error) {
                            console.warn(
                                "Notification icon failed:",
                                root.notification.appIcon,
                                source
                            )
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent

                    text: "󱅫"
                    color: root.accent
                    font.pixelSize: 18

                    visible: appIcon.status !== Image.Ready
                }
            }

            Text {
                Layout.fillWidth: true

                text: root.notification.appName || "Notification"
                color: root.foreground
                font.pixelSize: 12
                font.weight: Font.Medium
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }

            Rectangle {
                Layout.preferredWidth: 30 
                Layout.preferredHeight: 30
                color: trashcanhover.hovered ? Colors.md3.error : Colors.md3.error_container
                radius: trashcanhover.hovered ? 16 : 8
                
                Text {
                    anchors.centerIn: parent
                    id: trashcan
                    text: "󰩺"
                    color: trashcanhover.hovered ? Colors.md3.background : root.foreground
                    font.pixelSize: 21

                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 30

                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter

                    TapHandler {
                        onTapped: root.notification.dismiss()
                    }
                    HoverHandler {
                        id: trashcanhover
                    }
                }
                
                Behavior on radius {
                    NumberAnimation {
                        duration: 50 
                    }
                }
            }
        }

        // SUMMARY AND BODY
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                Layout.fillWidth: true

                text: root.notification.summary || ""
                color: root.accent
                font.pixelSize: 14
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }

            Text {
                Layout.fillWidth: true

                visible: (root.notification.body || "").length > 0
                text: root.notification.body || ""

                color: root.foreground
                font.pixelSize: 12
                wrapMode: Text.Wrap
                textFormat: Text.RichText
                maximumLineCount: 6
            }
        }
        
        // INLINE REPLY SECTION
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: root.notification.hasInlineReply

            TextField {
                id: replyField

                Layout.fillWidth: true
                implicitHeight: 38

                focus: false
                activeFocusOnTab: true

                TapHandler {
                    onTapped: {
                        replyField.forceActiveFocus(Qt.MouseFocusReason)
                    }
                }

                placeholderText: root.notification.inlineReplyPlaceholder || "Write a reply..."
                leftPadding: 12
                rightPadding: 12
                color: root.foreground
                placeholderTextColor: Qt.alpha(root.foreground, 0.55)
                selectionColor: root.accent
                selectedTextColor: root.surface

                background: Rectangle {
                    radius: 32
                    color: Colors.md3.surface_container_high
                    topRightRadius: 8
                    bottomRightRadius: 8
                }

                onAccepted: {
                    if (text.trim().length === 0)
                        return

                    root.notification.sendInlineReply(text)
                    text = ""
                    root.notification.dismiss()
                }
            }

            Button {
                text: "  󰒊  "
                implicitHeight: 38
                implicitWidth: 38
                enabled: replyField.text.trim().length > 0

                onClicked: {
                    root.notification.sendInlineReply(replyField.text)
                    replyField.text = ""
                    root.notification.dismiss()
                }

                contentItem: Text {
                    text: parent.text
                    color: parent.enabled ? Colors.md3.on_primary : Colors.md3.surface_container_highest
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                background: Rectangle {
                    radius: 10
                    color: parent.enabled ? Colors.md3.primary : Colors.md3.surface_container_high
                }
            }
        }

        // ACTION BUTTONS (using a Flow or a RowLayout with wrap capabilities)
        Flow {
            Layout.fillWidth: true
            spacing: 6
            visible: root.notification.actions.length > 0

            Repeater {
                model: root.notification.actions

                delegate: Button {
                    required property var modelData

                    // Give buttons a nice share of width or let them size automatically based on text length
                    implicitHeight: 32
                    implicitWidth: Math.max(80, contentItem.implicitWidth + 24)

                    text: modelData.text
                    
                    onClicked: {
                        modelData.invoke()
                        root.notification.dismiss()
                    }

                    contentItem: Text {
                        text: parent.text
                        color: root.accent
                        font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }

                    background: Rectangle {
                        radius: 10
                        color: parent.hovered
                            ? Qt.alpha(root.accent, 0.16)
                            : Qt.alpha(root.accent, 0.08)
                    }
                }
            }
        }
    }
}
