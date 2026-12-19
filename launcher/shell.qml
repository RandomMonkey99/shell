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
    WlrLayershell.namespace: "launcher"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    visible: false
    focusable: true
    color: "transparent"

    property string query: ""
    property bool wallpaperMode: false
    property bool useTextIcons: true
    property var wallpapers: []

    readonly property int maxCardHeight: 660
    readonly property int minCardHeight: 0
    readonly property int searchHeight: 56
    readonly property int cardPadding: 20
    readonly property int layoutSpacing: 16
    readonly property int delegateHeight: 46
    readonly property int delegateSpacing: 4

    readonly property var systemActions: [
        {
            type: "action",
            name: "Wallpaper Picker",
            subtitle: "Browse and apply wallpapers via matugen",
            icon: "",
            iconText: "󰋫",
            keywords: "wallpaper background theme matugen",
            run: () => {
                root.closeLauncher()
                Quickshell.execDetached(["qs", "-c", "wallpaper", "-d"])
            }
        },
        {
            type: "action",
            name: "Lyrics",
            subtitle: "Live lyrics for the current song",
            icon: "",
            iconText: "󰝚",
            keywords: "music lyrics song text",
            run: () => {
                root.closeLauncher()
                Quickshell.execDetached(["qs", "-c", "player"])
            }
        },
        {
            type: "action",
            name: "Assistant",
            subtitle: "Chat with an AI",
            icon:"",
            iconText:"󰟍",
            keywords: "ai assistant chat qwen",
            run: () => {
                root.closeLauncher()
                Quickshell.execDetached(["qs", "-c", "assistant"])
            }
        },
        {
            type: "action",
            name: "Reload Quickshell",
            subtitle: "Reload shell configuration",
            icon: "",
            iconText: "󰑓",
            keywords: "reload restart quickshell",
            run: () => {
                root.closeLauncher()
                Quickshell.reload(false)
            }
        },
        {
            type: "action",
            name: "Lock Screen",
            subtitle: "Lock current Wayland session",
            icon: "",
            iconText: "󰌾",
            keywords: "lock session screen",
            run: () => {
                Quickshell.execDetached(["qs", "-c", "lockscreen", "-d"])
                root.closeLauncher()
            }
        },
        {
            type: "action",
            name: "Suspend",
            subtitle: "Put system to sleep",
            icon: "",
            iconText: "󰤄",
            keywords: "sleep suspend hibernate",
            run: () => {
                Quickshell.execDetached(["systemctl", "suspend"])
                root.closeLauncher()
            }
        },
        {
            type: "action",
            name: "Reboot",
            subtitle: "Restart the computer",
            icon: "",
            iconText: "󰜉",
            keywords: "restart reboot",
            run: () => {
                Quickshell.execDetached(["systemctl", "reboot"])
                root.closeLauncher()
            }
        },
        {
            type: "action",
            name: "Shut Down",
            subtitle: "Power off the computer",
            icon: "",
            iconText: "󰐥",
            keywords: "poweroff shutdown turn off",
            run: () => {
                Quickshell.execDetached(["systemctl", "poweroff"])
                root.closeLauncher()
            }
        },
        {
            type: "action",
            name: "Clipboard",
            subtitle: "Show the clipboard history",
            icon: "",
            iconText: "󰈚",
            keywords: "clipboard clip paste copy history",
            run: () => {
                Quickshell.execDetached(["qs", "-c", "clipboard"])
                root.closeLauncher()
            }
        },
 
    ]

    readonly property var resultsModel: {
        const raw = root.query.trim()
        const q = raw.toLowerCase()

        // 1. Wallpaper picker sub-mode
        if (root.wallpaperMode) {
            const backItem = [{
                type: "back",
                name: "Back to Launcher",
                subtitle: "Return to apps and actions",
                icon: "go-previous",
                run: () => root.exitWallpaperMode()
            }]

            const matchingWalls = root.wallpapers
                .filter(path => q === "" || path.toLowerCase().includes(q))
                .map(path => ({
                    type: "wallpaper",
                    name: path.split("/").pop(),
                    subtitle: path,
                    icon: "image-x-generic",
                    path: path,
                    run: () => {
                        Quickshell.execDetached([
                            "awww", "img", path,
                            "--transition-type", "grow",
                            "--transition-duration", "1"
                        ])
                        root.closeLauncher()
                    }
                }))

            return backItem.concat(matchingWalls)
        }

        // 2. Shell command mode (> command)
        if (raw.startsWith(">")) {
            const cmd = raw.slice(1).trim()
            if (cmd === "")
                return [{
                    type: "command",
                    name: ">",
                    subtitle: "Runs via sh -c in the background",
                    icon: "utilities-terminal",
                    run: () => {}
                }]

            return [{
                type: "command",
                name: cmd,
                subtitle: "Runs via sh -c in the background",
                icon: "utilities-terminal",
                run: () => {
                    Quickshell.execDetached(["sh", "-c", cmd])
                    root.closeLauncher()
                }
            }]
        }

        // 3. Auto-detected Calculator (no '=' required)
        const calcResult = root.evaluateMath(raw)
        const items = []

        if (calcResult !== null) {
            items.push({
                type: "calc",
                name: raw.replace(/^=\s*/, "") + " = " + calcResult,
                subtitle: "Press Enter to copy " + calcResult,
                icon: "accessories-calculator",
                value: String(calcResult),
                run: () => {
                    Quickshell.execDetached(["wl-copy", String(calcResult)])
                    root.closeLauncher()
                }
            })
        }

        // 4. Explicit action filter (: action)
        if (raw.startsWith(":")) {
            const actionQuery = q.slice(1).trim()
            return items.concat(
                root.systemActions.filter(act =>
                    actionQuery === "" ||
                    act.name.toLowerCase().includes(actionQuery) ||
                    act.keywords.includes(actionQuery)
                )
            )
        }

        // 5. Combined Apps + Matching System Actions
        const apps = DesktopEntries.applications.values
            .filter(entry =>
                q === "" ||
                (entry.name || "").toLowerCase().includes(q) ||
                (entry.genericName || "").toLowerCase().includes(q) ||
                (entry.comment || "").toLowerCase().includes(q)
            )
            .map(entry => ({
                type: "app",
                name: entry.name || "Unnamed application",
                subtitle: entry.genericName || entry.comment || "",
                icon: entry.icon || "",
                entry: entry,
                run: () => {
                    entry.execute()
                    root.closeLauncher()
                }
            }))

        const matchedActions = q === ""
            ? []
            : root.systemActions.filter(act =>
                act.name.toLowerCase().includes(q) ||
                act.keywords.includes(q)
            )

        return items.concat(matchedActions, apps)
    }

    readonly property int desiredListHeight:
        resultsModel.length === 0
        ? delegateHeight
        : resultsModel.length * delegateHeight
            + (resultsModel.length - 1) * delegateSpacing

    function simplifyFormula(raw) {
        let input = raw.trim()
        if (input === "")
            return null

        // Allow explicit prefix ("simplify ..." or "~ ...") or auto-detect variables
        let expr = input
        if (/^simplify\s+/i.test(input)) {
            expr = input.replace(/^simplify\s+/i, "").trim()
        } else if (input.startsWith("~")) {
            expr = input.slice(1).trim()
        } else {
            // Skip numeric-only math (handled by evaluateMath) or commands/actions
            if (expr.startsWith("=") || expr.startsWith(">") || expr.startsWith(":"))
                return null
            if (!/[a-zA-Z]/.test(expr))
                return null
            // Ignore known math functions if no standalone variables exist
            const strippedFns = expr.replace(/\b(sqrt|sin|cos|tan|log|ln|abs|round|floor|ceil|pi)\b/gi, "")
            if (!/[a-zA-Z]/.test(strippedFns))
                return null
        }

        if (expr === "" || !/^[0-9a-zA-Z+\-*/^(). \t]+$/.test(expr))
            return null

        // Insert explicit '*' for implicit multiplication:
        // e.g. 2x -> 2*x, (x+1)(x-1) -> (x+1)*(x-1), 3(x+2) -> 3*(x+2), x(y+1) -> x*(y+1)
        expr = expr
            .replace(/(\d)([a-zA-Z(])/g, "$1*$2")
            .replace(/([a-zA-Z)])(\d)/g, "$1*$2")
            .replace(/\)\(/g, ")*(")
            .replace(/([a-zA-Z])\(/g, "$1*(")
            .replace(/\)([a-zA-Z])/g, ")*$1")

        // Map of canonical term key -> { coeff: number, vars: { [v]: exp } }
        function makePoly(coeff, vars = {}) {
            const cleanVars = {}
            for (const k of Object.keys(vars).sort()) {
                if (vars[k] > 0)
                    cleanVars[k] = vars[k]
            }
            const key = JSON.stringify(cleanVars)
            const map = {}
            if (Math.abs(coeff) > 1e-12)
                map[key] = { coeff: coeff, vars: cleanVars }
            return map
        }

        function addPolys(a, b, sign = 1) {
            const out = {}
            for (const [k, term] of Object.entries(a)) {
                out[k] = { coeff: term.coeff, vars: Object.assign({}, term.vars) }
            }
            for (const [k, term] of Object.entries(b)) {
                const delta = sign * term.coeff
                if (out[k]) {
                    out[k].coeff += delta
                    if (Math.abs(out[k].coeff) <= 1e-12)
                        delete out[k]
                } else if (Math.abs(delta) > 1e-12) {
                    out[k] = { coeff: delta, vars: Object.assign({}, term.vars) }
                }
            }
            return out
        }

        function mulPolys(a, b) {
            let out = {}
            for (const termA of Object.values(a)) {
                for (const termB of Object.values(b)) {
                    const mergedVars = Object.assign({}, termA.vars)
                    for (const [v, exp] of Object.entries(termB.vars)) {
                        mergedVars[v] = (mergedVars[v] || 0) + exp
                    }
                    out = addPolys(out, makePoly(termA.coeff * termB.coeff, mergedVars), 1)
                }
            }
            return out
        }

        function powPoly(poly, exponent) {
            if (!Number.isInteger(exponent) || exponent < 0 || exponent > 12)
                return null
            if (exponent === 0)
                return makePoly(1, {})
            let result = makePoly(1, {})
            for (let i = 0; i < exponent; i++) {
                result = mulPolys(result, poly)
            }
            return result
        }

        // Recursive descent parser for +, -, *, /, ^, parentheses
        let pos = 0
        const s = expr.replace(/\s+/g, "")

        function parseExpr() {
            let poly = parseTerm()
            while (pos < s.length && (s[pos] === "+" || s[pos] === "-")) {
                const op = s[pos++]
                const rhs = parseTerm()
                poly = addPolys(poly, rhs, op === "+" ? 1 : -1)
            }
            return poly
        }

        function parseTerm() {
            let poly = parseFactor()
            while (pos < s.length && (s[pos] === "*" || s[pos] === "/")) {
                const op = s[pos++]
                const rhs = parseFactor()
                if (op === "*") {
                    poly = mulPolys(poly, rhs)
                } else {
                    // Only allow division by a pure non-zero constant
                    const rhsTerms = Object.values(rhs)
                    if (rhsTerms.length !== 1 || Object.keys(rhsTerms[0].vars).length !== 0 || Math.abs(rhsTerms[0].coeff) <= 1e-12)
                        return null
                    poly = mulPolys(poly, makePoly(1 / rhsTerms[0].coeff, {}))
                }
            }
            return poly
        }

        function parseFactor() {
            if (s[pos] === "+") {
                pos++
                return parseFactor()
            }
            if (s[pos] === "-") {
                pos++
                return mulPolys(makePoly(-1, {}), parseFactor())
            }
            let base = parsePrimary()
            if (base && pos < s.length && s[pos] === "^") {
                pos++
                const expPoly = parseFactor()
                const expTerms = Object.values(expPoly)
                if (expTerms.length !== 1 || Object.keys(expTerms[0].vars).length !== 0)
                    return null
                base = powPoly(base, expTerms[0].coeff)
            }
            return base
        }

        function parsePrimary() {
            if (pos >= s.length)
                return null
            if (s[pos] === "(") {
                pos++
                const inner = parseExpr()
                if (s[pos] !== ")")
                    return null
                pos++
                return inner
            }
            const numMatch = s.slice(pos).match(/^[0-9]+(\.[0-9]+)?/)
            if (numMatch) {
                pos += numMatch[0].length
                return makePoly(parseFloat(numMatch[0]), {})
            }
            const varMatch = s.slice(pos).match(/^[a-zA-Z]+/)
            if (varMatch) {
                pos += varMatch[0].length
                return makePoly(1, { [varMatch[0]]: 1 })
            }
            return null
        }

        const parsed = parseExpr()
        if (!parsed || pos !== s.length)
            return null

        const formatted = root.formatPolynomial(parsed)
        return formatted || "0"
    }

    function formatPolynomial(polyMap) {
        const terms = Object.values(polyMap)
        if (terms.length === 0)
            return "0"

        // Sort higher total degree first, then alphabetically
        terms.sort((a, b) => {
            const degA = Object.values(a.vars).reduce((acc, v) => acc + v, 0)
            const degB = Object.values(b.vars).reduce((acc, v) => acc + v, 0)
            if (degB !== degA)
                return degB - degA
            return JSON.stringify(a.vars).localeCompare(JSON.stringify(b.vars))
        })

        let out = ""
        for (let i = 0; i < terms.length; i++) {
            const { coeff, vars } = terms[i]
            const roundedCoeff = Number(coeff.toFixed(8))
            if (Math.abs(roundedCoeff) <= 1e-12)
                continue

            const absCoeff = Math.abs(roundedCoeff)
            const varParts = Object.entries(vars).map(([name, exp]) =>
                exp === 1 ? name : name + "^" + exp
            )
            const hasVars = varParts.length > 0

            let termStr = ""
            if (!hasVars) {
                termStr = String(absCoeff)
            } else if (Math.abs(absCoeff - 1) <= 1e-12) {
                termStr = varParts.join("*")
            } else {
                termStr = String(absCoeff) + varParts.join("*")
            }

            if (out === "") {
                out += (roundedCoeff < 0 ? "-" : "") + termStr
            } else {
                out += (roundedCoeff < 0 ? " - " : " + ") + termStr
            }
        }

        return out || "0"
    }

    function evaluateMath(raw) {
        let expr = raw.startsWith("=") ? raw.slice(1).trim() : raw.trim()
        if (expr === "")
            return null

        // Auto-recognize math if it contains an operator OR a math function/constant
        const hasMathSignal = /[+\-*/%^()]/.test(expr)
            || /\b(sqrt|sin|cos|tan|log|ln|abs|round|floor|ceil|pi|e)\b/i.test(expr)

        if (!raw.startsWith("=") && !hasMathSignal)
            return null

        // Normalize common math notation to JS Math
        let normalized = expr
            .replace(/\^/g, "**")
            .replace(/\bpi\b/gi, "Math.PI")
            .replace(/\be\b/gi, "Math.E")
            .replace(/\bln\(/gi, "Math.log(")
            .replace(/\blog\(/gi, "Math.log10(")
            .replace(/\b(sqrt|sin|cos|tan|abs|round|floor|ceil)\(/gi, (_, fn) =>
                "Math." + fn.toLowerCase() + "("
            )

        // Strip allowed Math.* tokens to verify no arbitrary identifiers exist
        const sanitizedCheck = normalized.replace(/Math\.(PI|E|log10|log|sqrt|sin|cos|tan|abs|round|floor|ceil)/g, "")
        if (!/^[0-9+\-*/%.() \t]+$/.test(sanitizedCheck))
            return null

        try {
            const res = Function("\"use strict\"; return (" + normalized + ")")()
            if (typeof res === "number" && isFinite(res))
                return Number(res.toFixed(8))
        } catch (e) {
            return null
        }
        return null
    }

    function openLauncher() {
        root.wallpaperMode = false
        root.query = ""
        search.text = ""
        results.currentIndex = resultsModel.length > 0 ? 0 : -1
        root.visible = true
        search.forceActiveFocus()
    }

    function closeLauncher() {
        root.visible = false
        root.wallpaperMode = false
        root.query = ""
        search.text = ""
    }

    function enterWallpaperMode() {
        root.wallpaperMode = true
        root.query = ""
        search.text = ""
        wallpaperListProcess.running = true
        search.forceActiveFocus()
    }

    function exitWallpaperMode() {
        root.wallpaperMode = false
        root.query = ""
        search.text = ""
        search.forceActiveFocus()
    }

    function executeSelected() {
        const item = resultsModel[results.currentIndex]
        if (item && item.run)
            item.run()
    }

    // IPC handler for instant toggle: `qs ipc call launcher toggle`
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            if (root.visible)
                root.closeLauncher()
            else
                root.openLauncher()
        }

        function open(): void {
            if (!root.visible)
                root.openLauncher()
        }

        function close(): void {
            root.closeLauncher()
        }
    }

    // Scans ~/Pictures/Wallpapers when Wallpaper Picker is opened
    Process {
        id: wallpaperListProcess

        command: [
            "sh",
            "-c",
            "find \"$HOME/Pictures/Wallpapers\" -maxdepth 3 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | sort"
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text
                    .split("\n")
                    .map(s => s.trim())
                    .filter(s => s !== "")
                root.wallpapers = lines
                results.currentIndex = resultsModel.length > 0 ? 0 : -1
            }
        }
    }

    // Click outside closes the launcher
    MouseArea {
        anchors.fill: parent
        onClicked: root.closeLauncher()
    }

    // Main card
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
                Layout.minimumHeight: root.delegateHeight

                color: "transparent"
                radius: 16

                Text {
                    anchors.centerIn: parent
                    visible: resultsModel.length === 0
                    text: root.wallpaperMode
                        ? "No wallpapers found in ~/Pictures/Wallpapers"
                        : "Nothing found"

                    color: Colors.md3.on_surface_variant
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }

                ListView {
                    id: results

                    anchors.fill: parent
                    visible: count > 0
                    clip: true
                    spacing: root.delegateSpacing

                    model: root.resultsModel
                    currentIndex: root.resultsModel.length > 0 ? 0 : -1

                    boundsBehavior: Flickable.StopAtBounds
                    maximumFlickVelocity: 2000
                    flickDeceleration: 1200

                    delegate: Rectangle {
                        id: appDelegate

                        required property var modelData
                        required property int index

                        width: results.width
                        height: root.delegateHeight

                        radius: ListView.isCurrentItem ? 32 : 8

                        color: ListView.isCurrentItem
                            ? Colors.md3.secondary_container
                            : Colors.md3.surface_container_highest

                        topLeftRadius: index === 0 ? 32 :
                            ListView.isCurrentItem ? 32 : 8

                        topRightRadius: index === 0 ? 32 :
                            ListView.isCurrentItem ? 32 : 8

                        bottomLeftRadius:
                            index === ListView.view.count - 1 ? 32 :
                            ListView.isCurrentItem ? 32 : 8

                        bottomRightRadius:
                            index === ListView.view.count - 1 ? 32 :
                            ListView.isCurrentItem ? 32 : 8

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 14

                            Item {
                                id: iconSlot
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32

                                readonly property string textBadge:
                                    (root.useTextIcons && appDelegate.modelData.iconText)
                                        ? String(appDelegate.modelData.iconText)
                                        : ""

                                readonly property bool showText: textBadge.length > 0
                                readonly property bool showImage:
                                    !showText
                                    && appIcon.source.toString() !== ""
                                    && appIcon.status === Image.Ready

                                IconImage {
                                    id: appIcon

                                    anchors.fill: parent
                                    implicitSize: 32
                                    visible: iconSlot.showImage
                                    source: appDelegate.modelData.icon
                                        ? Quickshell.iconPath(
                                            appDelegate.modelData.icon,
                                            true
                                        )
                                        : ""
                                }

                                Text {
                                    id: appIconText
                                    anchors.centerIn: parent
                                    visible: iconSlot.showText
                                    text: iconSlot.textBadge
                                    color: Colors.md3.primary
                                    font.bold: true
                                    font.pixelSize: iconSlot.textBadge.length > 2 ? 11 : 32
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }

                                Item {
                                    anchors.fill: parent
                                    visible: !iconSlot.showText && !iconSlot.showImage

                                    Grid {
                                        anchors.centerIn: parent
                                        columns: 2
                                        spacing: 3

                                        Repeater {
                                            model: 4

                                            Rectangle {
                                                required property int index

                                                rotation: index === 1 ? 45 : 0
                                                width: 9
                                                height: 9
                                                radius: 2
                                                color: Colors.md3.primary
                                            }
                                        }
                                    }
                                }
                            }
                            RowLayout {
    id: textRow
    Layout.fillWidth: true
    spacing: 10

    Text {
        id: nameText
        Layout.preferredWidth: implicitWidth
        Layout.fillWidth: !subtitleText.visible
        text: appDelegate.modelData.name
        color: Colors.md3.on_surface
        font.pixelSize: 15
        font.weight: appDelegate.modelData.type === "calc"
            ? Font.Bold
            : Font.Normal
        elide: Text.ElideRight
    }

    Text {
        id: subtitleText
        Layout.fillWidth: true
        visible: text.length > 0
        text: appDelegate.modelData.subtitle || ""
        color: Colors.md3.on_surface_variant
        font.pixelSize: 13
        elide: Text.ElideRight
    }
}
                        }

                        HoverHandler {
                            onHoveredChanged: {
                                if (hovered)
                                    results.currentIndex = appDelegate.index
                            }
                        }

                        MouseArea {
                            anchors.fill: parent

                            onClicked: {
                                results.currentIndex = appDelegate.index
                                root.executeSelected()
                            }
                        }
                    }
                }
            }

            // Search
            TextField {
                id: search

                Layout.fillWidth: true
                Layout.preferredHeight: root.searchHeight

                placeholderText: root.wallpaperMode
                    ? "Filter wallpapers..."
                    : "Search apps, = math, > command, : actions"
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
                    results.currentIndex =
                        root.resultsModel.length > 0 ? 0 : -1
                }

                Keys.onEscapePressed: event => {
                    if (root.wallpaperMode)
                        root.exitWallpaperMode()
                    else
                        root.closeLauncher()
                    event.accepted = true
                }

                Keys.onDownPressed: event => {
                    if (results.count > 0)
                        results.currentIndex =
                            (results.currentIndex + 1) % results.count
                    event.accepted = true
                }

                Keys.onUpPressed: event => {
                    if (results.count > 0)
                        results.currentIndex =
                            (results.currentIndex - 1 + results.count)
                            % results.count
                    event.accepted = true
                }

                Keys.onReturnPressed: event => {
                    root.executeSelected()
                    event.accepted = true
                }

                Keys.onEnterPressed: event => {
                    root.executeSelected()
                    event.accepted = true
                }
            }
        }
    }
}
