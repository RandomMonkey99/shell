import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

FloatingWindow {
    id: root
    title: "Hyprland & Quickshell Settings"
    implicitWidth: 960
    implicitHeight: 660
    color: Colors.md3.surface

    // MD3 Shape Scale
    readonly property int radiusSmall: 8
    readonly property int radiusMedium: 12
    readonly property int radiusLarge: 16
    readonly property int radiusExtraLarge: 28

    readonly property string homeDir: Quickshell.env("HOME") || ("/home/" + (Quickshell.env("USER") || ""))
    readonly property string configFilePath: homeDir + "/.config/hypr/modules/variables.lua"
    readonly property string qsSettingsPath: homeDir + "/.config/quickshell/qs_settings.json"

    property int currentTab: 0
    property bool isLoaded: false
    property bool ignoreNextQsChange: false
    property string rawLuaText: ""
    property string saveState: "loading" // "loading" | "saving" | "saved" | "error"
    property string errorMsg: ""

    // Auto-fetched Quickshell JSON state & dynamic entries
    property var rawQsObject: ({})
    property var qsEntries: []

    readonly property var defaultCfg: ({
        apps: {
            terminal: "kitty",
            fileManager: "thunar",
            menu: "qs -c launcher ipc call launcher toggle",
            browser: "firefox",
            editor: "kitty nvim"
        },
        binds: { mainMod: "SUPER" },
        layout: { layout: "dwindle" },
        appearance: {
            gaps_in: 5,
            gaps_out: 10,
            border_size: 0,
            rounding: 16,
            active_opacity: 1,
            inactive_opacity: 1
        },
        input: {
            kb_layout: "ch",
            kb_variant: "fr_nodeadkeys",
            follow_mouse: 1,
            touchpad: { natural_scroll: false }
        }
    })

    property var cfg: JSON.parse(JSON.stringify(defaultCfg))

    // Direct file reader/writer for variables.lua
    FileView {
        id: luaFile
        path: root.configFilePath
        watchChanges: true
        blockWrites: false

        onLoaded: {
            root.rawLuaText = text()
            parseLuaValues(root.rawLuaText)
            root.isLoaded = true
            root.saveState = "saved"
        }

        onFileChanged: {
            if (root.saveState !== "saving") {
                reload()
            }
        }

        onLoadFailed: err => {
            root.saveState = "error"
            root.errorMsg = "Read failed: " + err
        }

        onSaveFailed: err => {
            root.saveState = "error"
            root.errorMsg = "Save failed: " + err
        }
    }

    // Real-time auto-fetching reader/writer for qs_settings.json
    FileView {
        id: qsSettingsFile
        path: root.qsSettingsPath
        watchChanges: true
        blockWrites: false

        onLoaded: {
            var raw = text().trim()
            if (raw.length === 0) return
            try {
                var parsed = JSON.parse(raw)
                root.rawQsObject = parsed
                root.rebuildQsEntries(parsed)
                if (root.saveState !== "saving") {
                    root.saveState = "saved"
                }
            } catch (e) {
                root.saveState = "error"
                root.errorMsg = "qs_settings.json error: " + e
            }
        }

        onFileChanged: {
            if (root.ignoreNextQsChange) {
                root.ignoreNextQsChange = false
                return
            }
            qsRealtimeReload.restart()
        }

        onLoadFailed: err => {
            root.saveState = "error"
            root.errorMsg = "qs_settings.json read failed: " + err
        }

        onSaveFailed: err => {
            root.saveState = "error"
            root.errorMsg = "qs_settings.json save failed: " + err
        }
    }

    // Brief timer so external editors writing in chunks finish before parsing
    Timer {
        id: qsRealtimeReload
        interval: 30
        repeat: false
        onTriggered: qsSettingsFile.reload()
    }

    // Fast debounce (50ms) for Lua edits
    Timer {
        id: saveDebounce
        interval: 50
        repeat: false
        onTriggered: root.flushLuaFile()
    }

    // Fast debounce (50ms) for qs_settings.json edits
    Timer {
        id: qsSaveDebounce
        interval: 50
        repeat: false
        onTriggered: root.flushQsFile()
    }

    function humanizeKey(key) {
        return String(key)
            .replace(/_/g, " ")
            .replace(/([a-z])([A-Z])/g, "$1 $2")
            .replace(/\b\w/g, c => c.toUpperCase())
    }

    function inferNumberBounds(key, val) {
        var n = Number(val) || 0
        if (key.indexOf("opacity") !== -1) {
            return { from: 0.0, to: 1.0, stepSize: 0.05, decimals: 2 }
        }
        if (key.indexOf("rounding") !== -1 || key.indexOf("radius") !== -1) {
            return { from: 0, to: Math.max(32, Math.ceil(n * 1.5)), stepSize: 1, decimals: 0 }
        }
        if (key.indexOf("gaps") !== -1) {
            return { from: 0, to: Math.max(60, Math.ceil(n * 1.5)), stepSize: 1, decimals: 0 }
        }
        var upper = Math.max(20, Math.ceil(Math.abs(n) * 2))
        var isFloat = (n % 1 !== 0)
        return {
            from: n < 0 ? -upper : 0,
            to: upper,
            stepSize: isFloat ? 0.1 : 1,
            decimals: isFloat ? 1 : 0
        }
    }

    function rebuildQsEntries(obj, prefix) {
        var list = []
        var keys = Object.keys(obj || {})
        for (var i = 0; i < keys.length; i++) {
            var k = keys[i]
            var v = obj[k]
            var fullPath = prefix ? (prefix + "." + k) : k
            var t = typeof v

            if (v !== null && t === "object" && !Array.isArray(v)) {
                list = list.concat(rebuildQsEntries(v, fullPath))
            } else if (t === "string") {
                list.push({
                    id: fullPath,
                    path: fullPath,
                    label: root.humanizeKey(k),
                    type: "string",
                    value: v,
                    from: 0, to: 1, stepSize: 1, decimals: 0
                })
            } else if (t === "boolean") {
                list.push({
                    id: fullPath,
                    path: fullPath,
                    label: root.humanizeKey(k),
                    type: "boolean",
                    value: v,
                    from: 0, to: 1, stepSize: 1, decimals: 0
                })
            } else if (t === "number") {
                var bounds = root.inferNumberBounds(k, v)
                list.push({
                    id: fullPath,
                    path: fullPath,
                    label: root.humanizeKey(k),
                    type: "number",
                    value: v,
                    from: bounds.from,
                    to: bounds.to,
                    stepSize: bounds.stepSize,
                    decimals: bounds.decimals
                })
            }
        }

        if (!prefix) {
            root.qsEntries = list
        }
        return list
    }

    function updateQsEntryValue(path, newVal) {
        var parts = String(path).split(".")
        var cursor = root.rawQsObject
        for (var i = 0; i < parts.length - 1; i++) {
            if (!cursor[parts[i]]) return
            cursor = cursor[parts[i]]
        }
        cursor[parts[parts.length - 1]] = newVal

        root.qsEntries = root.qsEntries.map(e => {
            if (e.id !== path) return e
            var copy = Object.assign({}, e)
            copy.value = newVal
            return copy
        })

        root.saveState = "saving"
        qsSaveDebounce.restart()
    }

    function flushQsFile() {
        root.ignoreNextQsChange = true
        qsSettingsFile.setText(JSON.stringify(root.rawQsObject, null, 2) + "\n")
        qsSettingsFile.save()
        root.saveState = "saved"
    }

    function escapeLuaString(str) {
        return String(str)
            .replace(/\\/g, "\\\\")
            .replace(/"/g, '\\"')
            .replace(/\n/g, "\\n")
            .replace(/\r/g, "\\r")
    }

    function extractString(src, key, fallback) {
        var re = new RegExp("\\b" + key + "\\s*=\\s*\"((?:\\\\.|[^\"\\\\])*)\"")
        var m = src.match(re)
        if (!m) return fallback
        return m[1]
            .replace(/\\"/g, '"')
            .replace(/\\n/g, "\n")
            .replace(/\\r/g, "\r")
            .replace(/\\\\/g, "\\")
    }

    function extractNumber(src, key, fallback) {
        var re = new RegExp("\\b" + key + "\\s*=\\s*(-?\\d+(?:\\.\\d+)?)")
        var m = src.match(re)
        return m ? Number(m[1]) : fallback
    }

    function extractBool(src, key, fallback) {
        var re = new RegExp("\\b" + key + "\\s*=\\s*(true|false)")
        var m = src.match(re)
        return m ? (m[1] === "true") : fallback
    }

    function parseLuaValues(src) {
        if (!src || src.trim() === "") return
        var next = JSON.parse(JSON.stringify(defaultCfg))

        next.apps.terminal = extractString(src, "terminal", next.apps.terminal)
        next.apps.fileManager = extractString(src, "fileManager", next.apps.fileManager)
        next.apps.menu = extractString(src, "menu", next.apps.menu)
        next.apps.browser = extractString(src, "browser", next.apps.browser)
        next.apps.editor = extractString(src, "editor", next.apps.editor)

        next.binds.mainMod = extractString(src, "mainMod", next.binds.mainMod)

        var layoutBlock = src.match(/layout\s*=\s*\{[\s\S]*?\n\t\}/)
        if (layoutBlock) {
            next.layout.layout = extractString(layoutBlock[0], "layout", next.layout.layout)
        }

        next.appearance.gaps_in = extractNumber(src, "gaps_in", next.appearance.gaps_in)
        next.appearance.gaps_out = extractNumber(src, "gaps_out", next.appearance.gaps_out)
        next.appearance.border_size = extractNumber(src, "border_size", next.appearance.border_size)
        next.appearance.rounding = extractNumber(src, "rounding", next.appearance.rounding)
        next.appearance.active_opacity = extractNumber(src, "active_opacity", next.appearance.active_opacity)
        next.appearance.inactive_opacity = extractNumber(src, "inactive_opacity", next.appearance.inactive_opacity)

        next.input.kb_layout = extractString(src, "kb_layout", next.input.kb_layout)
        next.input.kb_variant = extractString(src, "kb_variant", next.input.kb_variant)
        next.input.follow_mouse = extractNumber(src, "follow_mouse", next.input.follow_mouse)
        next.input.touchpad.natural_scroll = extractBool(src, "natural_scroll", next.input.touchpad.natural_scroll)

        root.cfg = next
    }

    function replaceKeyString(src, key, val) {
        var re = new RegExp("(\\b" + key + "\\s*=\\s*)\"(?:\\\\.|[^\"\\\\])*\"")
        return src.replace(re, "$1\"" + escapeLuaString(val) + "\"")
    }

    function replaceKeyScalar(src, key, val) {
        var re = new RegExp("(\\b" + key + "\\s*=\\s*)(?:-?\\d+(?:\\.\\d+)?|true|false)")
        return src.replace(re, "$1" + String(val))
    }

    function patchLuaText(baseText, data) {
        var out = baseText && baseText.trim().length > 0 ? baseText : (
            "return {\n" +
            "\tapps = {\n" +
            "\t\tterminal = \"kitty\",\n" +
            "\t\tfileManager = \"thunar\",\n" +
            "\t\tmenu = \"qs -c launcher ipc call launcher toggle\",\n" +
            "\t\tbrowser = \"firefox\",\n" +
            "\t\teditor = \"kitty nvim\",\n" +
            "\t},\n" +
            "\tbinds = {\n" +
            "\t\tmainMod = \"SUPER\",\n" +
            "\t},\n" +
            "\tlayout = {\n" +
            "\t\tlayout = \"dwindle\",\n" +
            "\t\tchange_layout = function(self, new_layout)\n" +
            "\t\t\tself.layout = new_layout\n" +
            "\t\tend,\n" +
            "\t},\n" +
            "\tappearance = {\n" +
            "\t\tgaps_in = 5,\n" +
            "\t\tgaps_out = 10,\n" +
            "\t\tborder_size = 0,\n" +
            "\t\trounding = 16,\n" +
            "\t\tactive_opacity = 1,\n" +
            "\t\tinactive_opacity = 1,\n" +
            "\t},\n" +
            "\tinput = {\n" +
            "\t\tkb_layout = \"ch\",\n" +
            "\t\tkb_variant = \"fr_nodeadkeys\",\n" +
            "\t\tfollow_mouse = 1,\n" +
            "\t\ttouchpad = {\n" +
            "\t\t\tnatural_scroll = false,\n" +
            "\t\t},\n" +
            "\t},\n" +
            "\tnotify = function(text)\n" +
            "\t\thl.exec_cmd(\"notify-send \" .. text)\n" +
            "\tend,\n" +
            "}\n"
        )

        out = replaceKeyString(out, "terminal", data.apps.terminal)
        out = replaceKeyString(out, "fileManager", data.apps.fileManager)
        out = replaceKeyString(out, "menu", data.apps.menu)
        out = replaceKeyString(out, "browser", data.apps.browser)
        out = replaceKeyString(out, "editor", data.apps.editor)
        out = replaceKeyString(out, "mainMod", data.binds.mainMod)

        out = out.replace(
            /(layout\s*=\s*\{[\s\S]*?\n\t\tlayout\s*=\s*)"(?:\\.|[^"\\])*"/,
            "$1\"" + escapeLuaString(data.layout.layout) + "\""
        )

        out = replaceKeyScalar(out, "gaps_in", data.appearance.gaps_in)
        out = replaceKeyScalar(out, "gaps_out", data.appearance.gaps_out)
        out = replaceKeyScalar(out, "border_size", data.appearance.border_size)
        out = replaceKeyScalar(out, "rounding", data.appearance.rounding)
        out = replaceKeyScalar(out, "active_opacity", data.appearance.active_opacity)
        out = replaceKeyScalar(out, "inactive_opacity", data.appearance.inactive_opacity)

        out = replaceKeyString(out, "kb_layout", data.input.kb_layout)
        out = replaceKeyString(out, "kb_variant", data.input.kb_variant)
        out = replaceKeyScalar(out, "follow_mouse", data.input.follow_mouse)
        out = replaceKeyScalar(out, "natural_scroll", data.input.touchpad.natural_scroll ? "true" : "false")

        return out
    }

    function flushLuaFile() {
        root.rawLuaText = patchLuaText(root.rawLuaText, root.cfg)
        luaFile.setText(root.rawLuaText)
        luaFile.save()
        root.saveState = "saved"
    }

    function setCfg(section, key, val) {
        if (!root.cfg[section]) return
        root.cfg[section][key] = val
        root.cfg = Object.assign({}, root.cfg)
        root.markDirty()
    }

    function markDirty() {
        if (!root.isLoaded) return
        root.saveState = "saving"
        root.cfgChanged()
        saveDebounce.restart()
    }

    Shortcut {
        sequence: "Escape"
        onActivated: Qt.quit()
    }

    // --- Material Design 3 Components ---
    component M3Card: Rectangle {
        property string heading: ""
        default property alias content: innerCol.data

        Layout.fillWidth: true
        implicitHeight: innerCol.implicitHeight + 36
        radius: root.radiusLarge
        color: Colors.md3.surface_container
        border.width: 1
        border.color: Colors.md3.outline_variant

        ColumnLayout {
            id: innerCol
            anchors.fill: parent
            anchors.margins: 18
            spacing: 16

            Text {
                visible: heading !== ""
                text: heading
                color: Colors.md3.primary
                font.pixelSize: 13
                font.weight: Font.Bold
                font.letterSpacing: 0.4
            }
        }
    }

    // M3 Filled Text Field: top-rounded container + bottom active indicator line
    component M3TextField: RowLayout {
        property string label: ""
        property string sublabel: ""
        property string value: ""
        signal edited(string newValue)

        Layout.fillWidth: true
        spacing: 16

        ColumnLayout {
            Layout.preferredWidth: 200
            spacing: 2
            Text {
                text: label
                color: Colors.md3.on_surface
                font.pixelSize: 14
                font.weight: Font.Medium
            }
            Text {
                visible: sublabel !== ""
                text: sublabel
                color: Colors.md3.on_surface_variant
                font.pixelSize: 11
                font.family: "monospace"
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 48
            topLeftRadius: root.radiusMedium
            topRightRadius: root.radiusMedium
            bottomLeftRadius: 0
            bottomRightRadius: 0
            color: inputField.activeFocus ? Colors.md3.surface_container_highest : Colors.md3.surface_container_high

            Behavior on color { ColorAnimation { duration: 120 } }

            TextInput {
                id: inputField
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.bottomMargin: 2
                verticalAlignment: TextInput.AlignVCenter
                color: Colors.md3.on_surface
                selectionColor: Colors.md3.primary_container
                selectedTextColor: Colors.md3.on_primary_container
                font.pixelSize: 14
                font.family: "monospace"
                text: value
                onTextEdited: edited(text)
            }

            // Bottom indicator bar (M3 filled text field spec)
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: inputField.activeFocus ? 2 : 1
                color: inputField.activeFocus ? Colors.md3.primary : Colors.md3.on_surface_variant

                Behavior on height { NumberAnimation { duration: 100 } }
                Behavior on color { ColorAnimation { duration: 120 } }
            }
        }
    }

    // M3 Slider: vertical pill/bar handle + active/inactive track gap
    component M3SliderRow: ColumnLayout {
        property string label: ""
        property string keyName: ""
        property real value: 0
        property real from: 0
        property real to: 50
        property real stepSize: 1
        property int decimals: 0
        signal moved(real newValue)

        Layout.fillWidth: true
        spacing: 6

        function clampAndStep(raw) {
            var clamped = Math.max(from, Math.min(to, raw))
            if (stepSize > 0) {
                clamped = from + Math.round((clamped - from) / stepSize) * stepSize
                clamped = Math.max(from, Math.min(to, clamped))
            }
            return Number(clamped.toFixed(decimals))
        }

        readonly property real ratio: (to > from) ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: label
                color: Colors.md3.on_surface
                font.pixelSize: 14
                font.weight: Font.Medium
            }
            Text {
                visible: keyName !== ""
                text: "(" + keyName + ")"
                color: Colors.md3.on_surface_variant
                font.pixelSize: 12
                font.family: "monospace"
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                radius: 8
                color: Colors.md3.secondary_container
                implicitWidth: valText.implicitWidth + 16
                implicitHeight: 26
                Text {
                    id: valText
                    anchors.centerIn: parent
                    text: Number(value).toFixed(decimals)
                    color: Colors.md3.on_secondary_container
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    font.family: "monospace"
                }
            }
        }

        Item {
            id: trackArea
            Layout.fillWidth: true
            height: 36

            readonly property real handleW: dragArea.pressed ? 4 : 6
            readonly property real gap: 6
            readonly property real usableSpan: Math.max(1, width - handleW)
            readonly property real handleX: ratio * usableSpan

            // Active track (left of handle, with gap)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: 0
                width: Math.max(0, trackArea.handleX - trackArea.gap)
                height: 8
                topLeftRadius: 4
                bottomLeftRadius: 4
                topRightRadius: 2
                bottomRightRadius: 2
                color: Colors.md3.primary
            }

            // Inactive track (right of handle, with gap)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                readonly property real rightStart: trackArea.handleX + trackArea.handleW + trackArea.gap
                x: Math.min(parent.width, rightStart)
                width: Math.max(0, parent.width - rightStart)
                height: 8
                topLeftRadius: 2
                bottomLeftRadius: 2
                topRightRadius: 4
                bottomRightRadius: 4
                color: Colors.md3.surface_container_highest
            }

            // M3 vertical pill handle
            Rectangle {
                id: handleBar
                x: trackArea.handleX
                y: (parent.height - height) / 2
                width: trackArea.handleW
                height: 28
                radius: width / 2
                color: Colors.md3.primary

                Behavior on width { NumberAnimation { duration: 90 } }
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor

                function updateFromX(mouseX) {
                    var r = Math.max(0, Math.min(1, (mouseX - trackArea.handleW / 2) / trackArea.usableSpan))
                    var nextVal = clampAndStep(from + r * (to - from))
                    if (nextVal !== value) {
                        value = nextVal
                        moved(nextVal)
                    }
                }

                onPressed: mouse => updateFromX(mouse.x)
                onPositionChanged: mouse => { if (pressed) updateFromX(mouse.x) }
            }
        }
    }

    // M3 Switch: 52x32 track with dynamic handle sizing
    component M3SwitchRow: RowLayout {
        property string label: ""
        property string sublabel: ""
        property bool checked: false
        signal toggled(bool newValue)

        Layout.fillWidth: true
        ColumnLayout {
            spacing: 2
            Text {
                text: label
                color: Colors.md3.on_surface
                font.pixelSize: 15
                font.weight: Font.Medium
            }
            Text {
                visible: sublabel !== ""
                text: sublabel
                color: Colors.md3.on_surface_variant
                font.pixelSize: 12
                font.family: "monospace"
            }
        }
        Item { Layout.fillWidth: true }

        Rectangle {
            id: switchTrack
            width: 52; height: 32; radius: 16
            color: checked ? Colors.md3.primary : Colors.md3.surface_container_highest
            border.width: checked ? 0 : 2
            border.color: Colors.md3.outline

            Behavior on color { ColorAnimation { duration: 120 } }

            Rectangle {
                readonly property int handleDiameter: switchArea.pressed ? 28 : (checked ? 24 : 16)
                width: handleDiameter
                height: checked ? 24 : handleDiameter
                radius: height / 2
                anchors.verticalCenter: parent.verticalCenter
                x: checked
                    ? parent.width - width - 4
                    : (switchArea.pressed ? 2 : 8)
                color: checked ? Colors.md3.on_primary : Colors.md3.outline

                Behavior on x { NumberAnimation { duration: 120 } }
                Behavior on width { NumberAnimation { duration: 90 } }
                Behavior on height { NumberAnimation { duration: 90 } }
            }

            MouseArea {
                id: switchArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: toggled(!checked)
            }
        }
    }

    // --- Main Window Layout ---
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // MD3 Navigation Drawer / Rail
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 220
            color: Colors.md3.surface_container_low

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 12
                    Layout.topMargin: 8
                    Layout.bottomMargin: 16
                    spacing: 2

                    Text {
                        text: "Hyprland & QS"
                        color: Colors.md3.on_surface
                        font.pixelSize: 20
                        font.weight: Font.Bold
                    }
                    Text {
                        text: "variables.lua & qs_settings.json"
                        color: Colors.md3.on_surface_variant
                        font.pixelSize: 11
                        font.family: "monospace"
                    }
                }

                Repeater {
                    model: [
                        { name: "Applications", icon: "󰀻" },
                        { name: "Appearance", icon: "󰏘" },
                        { name: "Layout & Binds", icon: "󰕮" },
                        { name: "Input & Touchpad", icon: "󰌌" },
                        { name: "Quickshell", icon: "󱗼" }
                    ]

                    delegate: Rectangle {
                        property bool active: root.currentTab === index
                        Layout.fillWidth: true
                        height: 48
                        radius: 24
                        color: active ? Colors.md3.secondary_container : (navHover.containsMouse ? Colors.md3.surface_container_high : "transparent")

                        Behavior on color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 12

                            Text {
                                text: modelData.icon
                                font.pixelSize: 18
                                color: active ? Colors.md3.on_secondary_container : Colors.md3.on_surface_variant
                            }
                            Text {
                                text: modelData.name
                                font.pixelSize: 14
                                font.weight: active ? Font.Bold : Font.Medium
                                color: active ? Colors.md3.on_secondary_container : Colors.md3.on_surface_variant
                            }
                            Item { Layout.fillWidth: true }
                        }

                        MouseArea {
                            id: navHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.currentTab = index
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                Rectangle {
                    Layout.fillWidth: true
                    height: 42
                    radius: 21
                    color: resetHover.containsMouse ? Colors.md3.surface_container_high : "transparent"
                    border.width: 1
                    border.color: Colors.md3.outline_variant

                    Text {
                        anchors.centerIn: parent
                        text: "Reset Defaults"
                        color: Colors.md3.on_surface_variant
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: resetHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.cfg = JSON.parse(JSON.stringify(root.defaultCfg))
                            root.markDirty()
                        }
                    }
                }
            }
        }

        // Right Content Area
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            anchors.margins: 28
            spacing: 20

            // Top App Bar
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 24
                Layout.leftMargin: 28
                Layout.rightMargin: 28

                ColumnLayout {
                    spacing: 2
                    Text {
                        text: ["Default Applications", "Appearance & Windows", "Layout & Keybinds", "Input & Touchpad", "Quickshell Settings"][root.currentTab]
                        color: Colors.md3.on_surface
                        font.pixelSize: 26
                        font.weight: Font.Bold
                    }
                    Text {
                        text: [
                            "Commands launched by keybindings and system actions",
                            "Window gaps, border thickness, rounding, and opacity",
                            "Tiling mode and primary modifier key",
                            "Keyboard layout, mouse focus behavior, and touchpad",
                            "Real-time auto-fetched keys from ~/.config/quickshell/qs_settings.json"
                        ][root.currentTab]
                        color: Colors.md3.on_surface_variant
                        font.pixelSize: 13
                    }
                }

                Item { Layout.fillWidth: true }

                // Live Status Pill
                Rectangle {
                    radius: 18
                    height: 36
                    implicitWidth: pillRow.implicitWidth + 24
                    color: root.saveState === "error"
                        ? Colors.md3.error_container
                        : (root.saveState === "saving"
                            ? Colors.md3.tertiary_container
                            : Colors.md3.primary_container)

                    Behavior on color { ColorAnimation { duration: 150 } }

                    RowLayout {
                        id: pillRow
                        anchors.centerIn: parent
                        spacing: 8

                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            color: root.saveState === "error"
                                ? Colors.md3.on_error_container
                                : (root.saveState === "saving"
                                    ? Colors.md3.on_tertiary_container
                                    : Colors.md3.on_primary_container)
                        }

                        Text {
                            text: root.saveState === "loading" ? "Loading..."
                                : root.saveState === "saving" ? "Writing..."
                                : root.saveState === "error" ? root.errorMsg
                                : "Live synced"
                            color: root.saveState === "error"
                                ? Colors.md3.on_error_container
                                : (root.saveState === "saving"
                                    ? Colors.md3.on_tertiary_container
                                    : Colors.md3.on_primary_container)
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                    }
                }
            }

            // Scrollable Page Stack
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 28
                Layout.rightMargin: 28
                Layout.bottomMargin: 24
                contentHeight: pageStack.implicitHeight + 20
                clip: true

                StackLayout {
                    id: pageStack
                    width: parent.width
                    currentIndex: root.currentTab

                    // TAB 0: APPS
                    ColumnLayout {
                        spacing: 16
                        M3Card {
                            heading: "CORE APPLICATIONS"
                            M3TextField {
                                label: "Terminal"
                                sublabel: "apps.terminal"
                                value: root.cfg.apps.terminal
                                onEdited: v => { root.cfg.apps.terminal = v; root.markDirty() }
                            }
                            M3TextField {
                                label: "File Manager"
                                sublabel: "apps.fileManager"
                                value: root.cfg.apps.fileManager
                                onEdited: v => { root.cfg.apps.fileManager = v; root.markDirty() }
                            }
                            M3TextField {
                                label: "Web Browser"
                                sublabel: "apps.browser"
                                value: root.cfg.apps.browser
                                onEdited: v => { root.cfg.apps.browser = v; root.markDirty() }
                            }
                            M3TextField {
                                label: "Code Editor"
                                sublabel: "apps.editor"
                                value: root.cfg.apps.editor
                                onEdited: v => { root.cfg.apps.editor = v; root.markDirty() }
                            }
                        }
                        M3Card {
                            heading: "SHELL & LAUNCHER"
                            M3TextField {
                                label: "App Launcher"
                                sublabel: "apps.menu"
                                value: root.cfg.apps.menu
                                onEdited: v => { root.cfg.apps.menu = v; root.markDirty() }
                            }
                        }
                    }

                    // TAB 1: APPEARANCE
                    ColumnLayout {
                        spacing: 16
                        M3Card {
                            heading: "GAPS & BORDERS"
                            M3SliderRow {
                                label: "Inner Gaps"
                                keyName: "gaps_in"
                                value: root.cfg.appearance.gaps_in
                                from: 0; to: 40; stepSize: 1
                                onMoved: v => root.setCfg("appearance", "gaps_in", v)
                            }
                            M3SliderRow {
                                label: "Outer Gaps"
                                keyName: "gaps_out"
                                value: root.cfg.appearance.gaps_out
                                from: 0; to: 60; stepSize: 1
                                onMoved: v => root.setCfg("appearance", "gaps_out", v)
                            }
                            M3SliderRow {
                                label: "Border Size"
                                keyName: "border_size"
                                value: root.cfg.appearance.border_size
                                from: 0; to: 10; stepSize: 1
                                onMoved: v => root.setCfg("appearance", "border_size", v)
                            }
                            M3SliderRow {
                                label: "Corner Rounding"
                                keyName: "rounding"
                                value: root.cfg.appearance.rounding
                                from: 0; to: 32; stepSize: 1
                                onMoved: v => root.setCfg("appearance", "rounding", v)
                            }
                        }
                        M3Card {
                            heading: "WINDOW OPACITY"
                            M3SliderRow {
                                label: "Active Window"
                                keyName: "active_opacity"
                                value: root.cfg.appearance.active_opacity
                                from: 0.2; to: 1.0; stepSize: 0.05; decimals: 2
                                onMoved: v => root.setCfg("appearance", "active_opacity", v)
                            }
                            M3SliderRow {
                                label: "Inactive Window"
                                keyName: "inactive_opacity"
                                value: root.cfg.appearance.inactive_opacity
                                from: 0.2; to: 1.0; stepSize: 0.05; decimals: 2
                                onMoved: v => root.setCfg("appearance", "inactive_opacity", v)
                            }
                        }
                    }

                    // TAB 2: LAYOUT & BINDS
                    ColumnLayout {
                        spacing: 16
                        M3Card {
                            heading: "WINDOW TILING"
                            RowLayout {
                                spacing: 10
                                Repeater {
                                    model: ["dwindle", "master", "scrolling"]
                                    delegate: Rectangle {
                                        property bool selected: root.cfg.layout.layout === modelData
                                        height: 42
                                        Layout.fillWidth: true
                                        radius: 21
                                        color: selected ? Colors.md3.secondary_container : "transparent"
                                        border.width: 1
                                        border.color: selected ? Colors.md3.secondary_container : Colors.md3.outline

                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: (selected ? "✓  " : "") + modelData
                                            color: selected ? Colors.md3.on_secondary_container : Colors.md3.on_surface
                                            font.weight: selected ? Font.Bold : Font.Medium
                                            font.pixelSize: 14
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.cfg.layout.layout = modelData
                                                root.markDirty()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        M3Card {
                            heading: "KEYBINDINGS"
                            M3TextField {
                                label: "Main Modifier"
                                sublabel: "binds.mainMod"
                                value: root.cfg.binds.mainMod
                                onEdited: v => { root.cfg.binds.mainMod = v; root.markDirty() }
                            }
                        }
                    }

                    // TAB 3: INPUT
                    ColumnLayout {
                        spacing: 16
                        M3Card {
                            heading: "KEYBOARD"
                            M3TextField {
                                label: "Keyboard Layout"
                                sublabel: "input.kb_layout"
                                value: root.cfg.input.kb_layout
                                onEdited: v => { root.cfg.input.kb_layout = v; root.markDirty() }
                            }
                            M3TextField {
                                label: "Keyboard Variant"
                                sublabel: "input.kb_variant"
                                value: root.cfg.input.kb_variant
                                onEdited: v => { root.cfg.input.kb_variant = v; root.markDirty() }
                            }
                        }
                        M3Card {
                            heading: "POINTER & TOUCHPAD"
                            M3SliderRow {
                                label: "Follow Mouse Mode"
                                keyName: "follow_mouse"
                                value: root.cfg.input.follow_mouse
                                from: 0; to: 3; stepSize: 1
                                onMoved: v => root.setCfg("input", "follow_mouse", v)
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Colors.md3.outline_variant
                            }

                            M3SwitchRow {
                                label: "Natural Scrolling"
                                sublabel: "input.touchpad.natural_scroll"
                                checked: Boolean(root.cfg.input.touchpad.natural_scroll)
                                onToggled: v => {
                                    root.cfg.input.touchpad.natural_scroll = v
                                    root.markDirty()
                                }
                            }
                        }
                    }

                    // TAB 4: AUTO-FETCHED QUICKSHELL SETTINGS (qs_settings.json)
                    ColumnLayout {
                        spacing: 16
                        M3Card {
                            heading: "AUTO-DETECTED QUICKSHELL KEYS (" + root.qsEntries.length + ")"

                            Repeater {
                                model: root.qsEntries

                                delegate: ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    M3TextField {
                                        visible: modelData.type === "string"
                                        label: modelData.label
                                        sublabel: modelData.path
                                        value: String(modelData.value)
                                        onEdited: v => root.updateQsEntryValue(modelData.id, v)
                                    }

                                    M3SliderRow {
                                        visible: modelData.type === "number"
                                        label: modelData.label
                                        keyName: modelData.path
                                        value: Number(modelData.value)
                                        from: modelData.from
                                        to: modelData.to
                                        stepSize: modelData.stepSize
                                        decimals: modelData.decimals
                                        onMoved: v => root.updateQsEntryValue(modelData.id, v)
                                    }

                                    M3SwitchRow {
                                        visible: modelData.type === "boolean"
                                        label: modelData.label
                                        sublabel: modelData.path
                                        checked: Boolean(modelData.value)
                                        onToggled: v => root.updateQsEntryValue(modelData.id, v)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
