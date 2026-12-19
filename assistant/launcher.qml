import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "./components/"
import "Colors.qml"

PanelWindow {
    id: root

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "assistant"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    visible: false
    focusable: true
    color: "transparent"

    // --- Local Ollama Config (Fast & Low RAM/CPU) ---
    property string ollamaChatUrl: "http://localhost:11434/api/chat"
    property string modelName: "qwen2.5:0.5b"
    property string userIconGlyph: "󰀄"
    property string aiIconGlyph: "󰟍"

    property string query: ""
    property string aiPromptUsed: ""
    property string aiErrorDetail: ""
    property bool aiLoading: false
    property bool aiError: false
    property var chatHistory: []

    readonly property var bubblesModel: {
        const items = []
        for (let i = 0; i < root.chatHistory.length; i++) {
            const msg = root.chatHistory[i]
            items.push({
                sender: msg.role === "user" ? "user" : "ai",
                text: msg.content,
                isError: false,
                isLoading: false
            })
        }

        if (root.aiLoading) {
            if (root.aiPromptUsed !== "") {
                items.push({
                    sender: "user",
                    text: root.aiPromptUsed,
                    isError: false,
                    isLoading: false
                })
            }
            items.push({
                sender: "ai",
                text: "Thinking...",
                isError: false,
                isLoading: true
            })
        } else if (root.aiError && root.aiPromptUsed !== "") {
            items.push({
                sender: "user",
                text: root.aiPromptUsed,
                isError: false,
                isLoading: false
            })
            items.push({
                sender: "ai",
                text: root.aiErrorDetail !== ""
                    ? root.aiErrorDetail
                    : "Ollama request failed. Make sure Ollama is running and qwen2.5:0.5b is pulled.",
                isError: true,
                isLoading: false
            })
        }

        return items
    }

    readonly property int maxCardHeight: 660
    readonly property int minCardHeight: 0
    readonly property int searchHeight: 56
    readonly property int cardPadding: 20
    readonly property int layoutSpacing: 16
    readonly property int bubbleSpacing: 10
    readonly property int emptyHeight: 54

    readonly property int desiredListHeight: {
        if (bubblesModel.length === 0)
            return emptyHeight

        let total = 0
        for (let i = 0; i < bubblesModel.length; i++) {
            total += estimateBubbleHeight(bubblesModel[i].text)
            if (i > 0)
                total += bubbleSpacing
        }
        return total
    }

    function estimateBubbleHeight(text) {
        const usableWidth = Math.min(1200, root.width - 32) - root.cardPadding * 2 - 96
        const charsPerLine = Math.max(24, Math.floor(usableWidth / 8.5))
        const paragraphs = String(text || "").split("\n")
        let lines = 0
        for (let p of paragraphs) {
            lines += Math.max(1, Math.ceil(p.length / charsPerLine))
        }
        return Math.max(46, lines * 20 + 24)
    }

    function sendPrompt(promptText) {
        const cleanPrompt = (promptText || "").trim()
        if (!cleanPrompt || root.aiLoading)
            return

        root.aiLoading = true
        root.aiError = false
        root.aiErrorDetail = ""
        root.aiPromptUsed = cleanPrompt
        root.query = ""
        search.text = ""

        const messages = root.chatHistory.slice(-4).concat([
            { role: "user", content: cleanPrompt }
        ])

        const payload = JSON.stringify({
            model: root.modelName,
            messages: messages,
            stream: false,
            keep_alive: "30m",
            options: {
                num_predict: 256,
                num_ctx: 1024
            }
        })

        aiProcess.command = [
            "curl", "-sS", "--max-time", "120",
            root.ollamaChatUrl,
            "-H", "Content-Type: application/json",
            "-d", payload
        ]
        aiProcess.running = true

        Qt.callLater(() => chatView.positionViewAtEnd())
    }

    // Reopens overlay while keeping chatHistory intact in the background
    function openAssistant(initialText = "") {
        root.query = initialText
        search.text = initialText
        root.visible = true
        search.forceActiveFocus()
        Qt.callLater(() => chatView.positionViewAtEnd())
    }

    // Hides window while leaving chatHistory alive in the background
    function closeAssistant() {
        root.visible = false
        root.query = ""
        search.text = ""
    }

    function clearChat() {
        root.chatHistory = []
        root.aiPromptUsed = ""
        root.aiError = false
        root.aiErrorDetail = ""
    }

    function copyLatestAiReply() {
        for (let i = root.chatHistory.length - 1; i >= 0; i--) {
            if (root.chatHistory[i].role === "assistant") {
                Quickshell.execDetached(["wl-copy", root.chatHistory[i].content])
                root.closeAssistant()
                return
            }
        }
    }

    IpcHandler {
        target: "assistant"

        function toggle(): void {
            if (root.visible)
                root.closeAssistant()
            else
                root.openAssistant("")
        }

        function open(): void {
            root.openAssistant("")
        }

        function close(): void {
            root.closeAssistant()
        }

        function clear(): void {
            root.clearChat()
        }
    }

    Process {
        id: aiProcess

        stdout: StdioCollector {
            onStreamFinished: {
                root.aiLoading = false
                try {
                    const data = JSON.parse(this.text)
                    let replyText = ""

                    if (data.message && typeof data.message.content === "string") {
                        replyText = data.message.content.trim()
                    } else if (data.choices && data.choices[0] && data.choices[0].message) {
                        replyText = String(data.choices[0].message.content || "").trim()
                    } else if (data.error) {
                        root.aiError = true
                        replyText = typeof data.error === "string"
                            ? data.error
                            : (data.error.message || JSON.stringify(data.error))
                        root.aiErrorDetail = replyText
                    } else {
                        root.aiError = true
                        root.aiErrorDetail = "Unexpected Ollama response: " + this.text.slice(0, 180)
                    }

                    if (!root.aiError && replyText !== "") {
                        root.chatHistory = root.chatHistory.slice(-6).concat([
                            { role: "user", content: root.aiPromptUsed },
                            { role: "assistant", content: replyText }
                        ])
                        root.aiPromptUsed = ""
                        root.aiErrorDetail = ""
                    } else if (!root.aiError) {
                        root.aiError = true
                        root.aiErrorDetail = "Empty reply from model"
                    }
                } catch (err) {
                    root.aiError = true
                    const snippet = (this.text || "").trim().slice(0, 180)
                    root.aiErrorDetail = snippet !== ""
                        ? "Non-JSON response: " + snippet
                        : "Parse error: " + err
                }
                Qt.callLater(() => chatView.positionViewAtEnd())
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const errLine = (this.text || "").trim()
                if (errLine !== "" && root.aiErrorDetail === "") {
                    root.aiErrorDetail = errLine
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 && root.aiLoading) {
                root.aiLoading = false
                root.aiError = true
                if (root.aiErrorDetail === "") {
                    root.aiErrorDetail = "curl exited with code " + exitCode + " (is Ollama running?)"
                }
                Qt.callLater(() => chatView.positionViewAtEnd())
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.closeAssistant()
    }

    Rectangle {
        id: card

        width: Math.min(1200, root.width - 32)

        height: Math.min(
            root.maxCardHeight,
            Math.max(
                root.minCardHeight,
                root.cardPadding * 2
                    + root.searchHeight
                    + root.layoutSpacing
                    + root.desiredListHeight
            )
        )

        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }

        radius: 28
        bottomLeftRadius: 0
        bottomRightRadius: 0

        color: Colors.md3.surface_container

        Behavior on height {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: mouse.accepted = true
        }

        ColumnLayout {
            anchors {
                fill: parent
                margins: root.cardPadding
            }

            spacing: root.layoutSpacing

            ClippingRectangle {
                id: listClip

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: root.emptyHeight

                color: "transparent"
                radius: 16

                Text {
                    anchors.centerIn: parent
                    visible: chatView.count === 0
                    text: "Type a message and press Enter"
                    color: Colors.md3.on_surface_variant
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }

                ListView {
                    id: chatView

                    anchors.fill: parent
                    visible: count > 0
                    clip: true
                    spacing: root.bubbleSpacing

                    model: root.bubblesModel

                    boundsBehavior: Flickable.StopAtBounds
                    maximumFlickVelocity: 2000
                    flickDeceleration: 1200

                    delegate: Item {
                        id: bubbleRow

                        required property var modelData
                        required property int index

                        readonly property bool isUser: modelData.sender === "user"
                        readonly property int maxBubbleWidth: Math.floor(chatView.width * 0.72)

                        width: chatView.width
                        height: bubbleLayout.implicitHeight

                        RowLayout {
                            id: bubbleLayout

                            width: Math.min(bubbleRow.maxBubbleWidth, bubbleContent.implicitWidth + avatarSlot.width + spacing)
                            anchors.right: bubbleRow.isUser ? parent.right : undefined
                            anchors.left: bubbleRow.isUser ? undefined : parent.left
                            layoutDirection: bubbleRow.isUser ? Qt.RightToLeft : Qt.LeftToRight
                            spacing: 10

                            // Avatar badge (User on right, AI on left)
                            Rectangle {
                                id: avatarSlot
                                Layout.alignment: Qt.AlignBottom
                                width: 40
                                height: 40
                                radius: 17
                                topRightRadius: !bubbleRow.isUser ? 4 : 17
                                bottomRightRadius: !bubbleRow.isUser ? 4 : 17
                                topLeftRadius: bubbleRow.isUser ? 4 : 17
                                bottomLeftRadius: bubbleRow.isUser ? 4 : 17

                                color: bubbleRow.isUser
                                    ? Colors.md3.primary_container
                                    : (bubbleRow.modelData.isError
                                        ? Colors.md3.error_container
                                        : Colors.md3.secondary_container)

                                Text {
                                    anchors.centerIn: parent
                                    text: bubbleRow.isUser ? root.userIconGlyph : root.aiIconGlyph
                                    color: bubbleRow.isUser
                                        ? Colors.md3.on_primary_container
                                        : (bubbleRow.modelData.isError
                                            ? Colors.md3.on_error_container
                                            : Colors.md3.on_secondary_container)
                                    font.bold: true
                                    font.pixelSize: bubbleRow.isUser ? 18 : 16
                                }
                            }

                            // Chat bubble
                            Rectangle {
                                id: bubbleContent
                                Layout.maximumWidth: bubbleRow.maxBubbleWidth - avatarSlot.width - bubbleLayout.spacing
                                implicitWidth: bubbleText.implicitWidth + 28
                                implicitHeight: bubbleText.implicitHeight + 20

                                radius: 20
                                topLeftRadius: bubbleRow.isUser ? 20 : 4
                                topRightRadius: bubbleRow.isUser ? 4 : 20
                                bottomLeftRadius: bubbleRow.isUser ? 20 : 4
                                bottomRightRadius: bubbleRow.isUser ? 4 : 20

                                color: bubbleRow.isUser
                                    ? Colors.md3.primary
                                    : (bubbleRow.modelData.isError
                                        ? Colors.md3.error_container
                                        : Colors.md3.surface_container_highest)

                                Text {
                                    id: bubbleText
                                    anchors {
                                        fill: parent
                                        leftMargin: 14
                                        rightMargin: 14
                                        topMargin: 10
                                        bottomMargin: 10
                                    }
                                    text: bubbleRow.modelData.text
                                    wrapMode: Text.Wrap
                                    font.pixelSize: 15
                                    color: bubbleRow.isUser
                                        ? Colors.md3.on_primary
                                        : (bubbleRow.modelData.isError
                                            ? Colors.md3.on_error_container
                                            : Colors.md3.on_surface)
                                            onTextChanged: {
                                                if (!root.visible && !bubbleRow.isUser)
                                                    Quickshell.execDetached(["notify-send", "-a", "Assistant", bubbleRow.modelData.text])
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!bubbleRow.modelData.isLoading) {
                                            Quickshell.execDetached(["wl-copy", bubbleRow.modelData.text])
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            TextField {
                id: search

                Layout.fillWidth: true
                Layout.preferredHeight: root.searchHeight

                placeholderText: "Message Qwen..."
                placeholderTextColor: Colors.md3.on_surface_variant

                color: Colors.md3.on_surface
                font.pixelSize: 16

                leftPadding: 16
                rightPadding: 16

                selectByMouse: true
                verticalAlignment: TextInput.AlignVCenter

                cursorDelegate: Rectangle {
                    width: 2
                    radius: 1
                    color: Colors.md3.primary
                }

                background: Rectangle {
                    radius: 12

                    color: search.activeFocus
                        ? Colors.md3.surface_container_highest
                        : Colors.md3.surface_container_high

                    border.width: search.activeFocus ? 2 : 1

                    border.color: search.activeFocus
                        ? Colors.md3.primary
                        : Colors.md3.outline_variant
                }

                onTextChanged: {
                    root.query = text
                }

                Keys.onEscapePressed: event => {
                    root.closeAssistant()
                    event.accepted = true
                }

                Keys.onDownPressed: event => {
                    chatView.contentY = Math.min(
                        Math.max(0, chatView.contentHeight - chatView.height),
                        chatView.contentY + 60
                    )
                    event.accepted = true
                }

                Keys.onUpPressed: event => {
                    chatView.contentY = Math.max(0, chatView.contentY - 60)
                    event.accepted = true
                }

                Keys.onReturnPressed: event => {
                    const msg = root.query.trim()
                    if (msg !== "") {
                        root.sendPrompt(msg)
                    } else if (root.chatHistory.length > 0) {
                        root.copyLatestAiReply()
                    }
                    event.accepted = true
                }

                Keys.onEnterPressed: event => {
                    const msg = root.query.trim()
                    if (msg !== "") {
                        root.sendPrompt(msg)
                    } else if (root.chatHistory.length > 0) {
                        root.copyLatestAiReply()
                    }
                    event.accepted = true
                }
            }
        }
    }
}
