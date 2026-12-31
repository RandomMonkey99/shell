import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Window
import Quickshell
import Quickshell.Io

Window {
    id: root
    title: "EndeavourOS Store"
    width: 1120
    height: 700
    visible: true
    color: Colors.md3.surface

    // Font family for Material Icons (requires ttf-material-symbols-variable)
    property string iconFont: "Material Symbols Rounded"

    // M3 Expressive Navigation Rail state (collapsed 80dp ↔ expanded 248dp)
    property bool railExpanded: true

    // App state
    property string activeSection: "explore"
    property string activeSource: "all"
    property string searchQuery: ""
    property bool isLoading: false
    property string loadingLabel: "Loading packages..."
    property int updatesCount: 0
    property real shapePhase: 0

    ListModel {
        id: pkgModel
    }

    // Play Store-style morphing progress animation
    NumberAnimation {
        target: shapeRotator
        property: "rotation"
        running: root.isLoading
        from: 0
        to: 360
        duration: 4200
        loops: Animation.Infinite
    }

    SequentialAnimation {
        running: root.isLoading
        loops: Animation.Infinite
        NumberAnimation { target: root; property: "shapePhase"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "shapePhase"; from: 1; to: 0; duration: 900; easing.type: Easing.InOutSine }
    }

    onShapePhaseChanged: {
        if (root.isLoading) shapeCanvas.requestPaint()
    }

    // --- Backend Processes ---

    Process {
        id: searchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.parseSearchOutput(this.text)
                root.isLoading = false
            }
        }
    }

    Process {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.parseSimpleLines(this.text)
                root.isLoading = false
            }
        }
    }

    Process {
        id: actionProc
        property string lastPkg: ""

        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text.trim() !== "") {
                    console.log("[EOS Store]", this.text)
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text.trim() !== "") {
                    console.warn("[EOS Store]", this.text)
                }
            }
        }
        onExited: function(exitCode) {
            root.isLoading = false
            if (exitCode === 0) {
                root.loadingLabel = "Done: " + actionProc.lastPkg
                root.reloadCurrentView()
            } else {
                root.loadingLabel = "Action failed (code " + exitCode + ")"
            }
        }
    }

    function shQuote(str) {
        return "'" + str.replace(/'/g, "'\\''") + "'"
    }

    function activeSectionLabel() {
        for (var i = 0; i < root.navCategories.length; i++) {
            if (root.navCategories[i].id === root.activeSection) {
                return root.navCategories[i].label
            }
        }
        return "Explore"
    }

    function runSearch() {
        var q = root.searchQuery.trim()
        if (q === "") return
        root.activeSection = "explore"
        root.loadingLabel = "Searching packages..."
        root.isLoading = true
        pkgModel.clear()
        var cmd = "yay -Ss " + shQuote(q) + " 2>/dev/null | head -n 120"
        searchProc.command = ["sh", "-c", cmd]
        searchProc.running = true
    }

    function loadCategory(sectionId, label, query, isGroup) {
        root.activeSection = sectionId
        if (sectionId === "installed") {
            root.loadingLabel = "Loading installed packages..."
            root.isLoading = true
            pkgModel.clear()
            listProc.command = ["sh", "-c", "pacman -Qe 2>/dev/null | head -n 120"]
            listProc.running = true
            return
        }
        if (sectionId === "updates") {
            root.loadingLabel = "Checking updates..."
            root.isLoading = true
            pkgModel.clear()
            listProc.command = ["sh", "-c", "checkupdates 2>/dev/null; yay -Qua 2>/dev/null"]
            listProc.running = true
            return
        }
        if (sectionId === "explore" && !query) {
            pkgModel.clear()
            return
        }
        root.loadingLabel = "Loading " + label + "..."
        root.isLoading = true
        pkgModel.clear()
        var sub = isGroup
            ? ("pacman -Sg " + shQuote(query) + " 2>/dev/null | head -n 60")
            : ("yay -Ss " + shQuote(query) + " 2>/dev/null | head -n 100")
        searchProc.command = ["sh", "-c", sub]
        searchProc.running = true
    }

    function reloadCurrentView() {
        if (root.activeSection === "explore" && root.searchQuery.trim() !== "") {
            root.runSearch()
        } else if (root.activeSection === "installed" || root.activeSection === "updates") {
            root.loadCategory(root.activeSection, root.activeSectionLabel(), "", false)
        }
    }

    function runBackgroundAction(source, action, pkgName) {
        var pkg = pkgName ? root.shQuote(pkgName) : ""
        var cmd = ""

        if (action === "update-all") {
            root.loadingLabel = "Updating system..."
            cmd = "pkexec pacman -Syu --noconfirm"
            actionProc.lastPkg = "System update"
        } else if (action === "remove") {
            root.loadingLabel = "Removing " + pkgName + "..."
            cmd = "pkexec pacman -Rns --noconfirm " + pkg
            actionProc.lastPkg = pkgName
        } else {
            root.loadingLabel = "Installing " + pkgName + "..."
            if (source === "AUR") {
                cmd = "yay -S --noconfirm --sudo pkexec " + pkg
            } else {
                cmd = "pkexec pacman -S --noconfirm " + pkg
            }
            actionProc.lastPkg = pkgName
        }

        root.isLoading = true
        actionProc.command = ["sh", "-c", cmd]
        actionProc.running = true
    }

    function parseSearchOutput(text) {
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i]
            if (line.length > 0 && line.charAt(0) !== " " && line.charAt(0) !== "\t") {
                var parts = line.trim().split(/\s+/)
                var repoName = parts[0].split("/")
                var repo = repoName.length > 1 ? repoName[0].toUpperCase() : "AUR"
                var name = repoName.length > 1 ? repoName[1] : parts[0]
                var ver = parts.length > 1 ? parts[1] : ""
                var installed = line.indexOf("(Installed") !== -1 || line.indexOf("[installed") !== -1
                var desc = (i + 1 < lines.length && lines[i + 1].indexOf("    ") === 0)
                    ? lines[i + 1].trim()
                    : "No description available."

                if (root.activeSource === "repo" && repo === "AUR") {
                    i++
                    continue
                }
                if (root.activeSource === "aur" && repo !== "AUR") {
                    i++
                    continue
                }

                pkgModel.append({
                    source: repo,
                    name: name,
                    version: ver,
                    description: desc,
                    installed: installed,
                    isUpdate: false
                })
                i++
            }
        }
    }

    function parseSimpleLines(text) {
        var lines = text.split("\n")
        var count = 0
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim()
            if (!line) continue
            var parts = line.split(/\s+/)
            var isUpd = root.activeSection === "updates"
            var ver = isUpd && parts.length >= 4
                ? (parts[1] + " -> " + parts[3])
                : (parts.length > 1 ? parts[1] : "")
            pkgModel.append({
                source: isUpd ? "UPD" : "PKG",
                name: parts[0],
                version: ver,
                description: isUpd ? "Update available" : "Installed package",
                installed: true,
                isUpdate: isUpd
            })
            count++
        }
        if (root.activeSection === "updates") {
            root.updatesCount = count
        }
    }

    // Standard Material Symbols ligature names (KDE Discover-style categories)
    readonly property var navCategories: [
        { id: "explore",    label: "Explore",     icon: "explore",        query: "",          isGroup: false },
        { id: "internet",   label: "Internet",    icon: "public",         query: "browser",   isGroup: false },
        { id: "multimedia", label: "Multimedia",  icon: "play_circle",    query: "video",     isGroup: false },
        { id: "games",      label: "Games",       icon: "sports_esports", query: "game",      isGroup: false },
        { id: "office",     label: "Office",      icon: "description",    query: "office",    isGroup: false },
        { id: "dev",        label: "Development", icon: "code",           query: "editor",    isGroup: false },
        { id: "system",     label: "System",      icon: "settings",       query: "xorg-apps", isGroup: true  },
        { id: "installed",  label: "Installed",   icon: "inventory_2",    query: "",          isGroup: false },
        { id: "updates",    label: "Updates",     icon: "update",         query: "",          isGroup: false }
    ]

    // --- UI Layout ---

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // M3 Navigation Rail (80dp collapsed ↔ 248dp expanded)
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: root.railExpanded ? 248 : 80
            color: Colors.md3.surface_container_low

            Behavior on Layout.preferredWidth {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 16
                anchors.bottomMargin: 16
                spacing: 4

                // Menu toggle row (strictly centered 48x48 touch target)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    Layout.bottomMargin: 12

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.railExpanded ? 16 : 0
                        anchors.rightMargin: root.railExpanded ? 16 : 0
                        spacing: 12

                        Item {
                            Layout.alignment: root.railExpanded ? Qt.AlignVCenter : Qt.AlignHCenter
                            Layout.preferredWidth: 48
                            Layout.preferredHeight: 48

                            Rectangle {
                                anchors.fill: parent
                                radius: 24
                                color: menuMouse.containsMouse ? Colors.md3.surface_container_highest : "transparent"
                            }

                            Text {
                                anchors.centerIn: parent
                                text: root.railExpanded ? "menu_open" : "menu"
                                font.family: root.iconFont
                                font.pixelSize: 24
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                color: Colors.md3.on_surface_variant
                            }

                            MouseArea {
                                id: menuMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.railExpanded = !root.railExpanded
                            }
                        }

                        Text {
                            visible: root.railExpanded
                            text: "EOS Store"
                            font.pixelSize: 18
                            font.weight: Font.Medium
                            color: Colors.md3.on_surface
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentHeight: railCol.implicitHeight
                    clip: true

                    ColumnLayout {
                        id: railCol
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: root.navCategories

                            delegate: ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                // Section label in expanded rail
                                Text {
                                    visible: root.railExpanded && (modelData.id === "internet" || modelData.id === "installed")
                                    text: modelData.id === "internet" ? "Categories" : "Library"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    color: Colors.md3.on_surface_variant
                                    Layout.leftMargin: 28
                                    Layout.topMargin: 14
                                    Layout.bottomMargin: 6
                                }

                                // Subtle divider in collapsed rail
                                Rectangle {
                                    visible: !root.railExpanded && (modelData.id === "internet" || modelData.id === "installed")
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 20
                                    Layout.rightMargin: 20
                                    Layout.topMargin: 8
                                    Layout.bottomMargin: 8
                                    height: 1
                                    color: Colors.md3.outline_variant
                                }

                                // Full-width target item
                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: root.railExpanded ? 52 : 64

                                    // Expanded pill item
                                    Rectangle {
                                        visible: root.railExpanded
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        anchors.topMargin: 2
                                        anchors.bottomMargin: 2
                                        radius: 24
                                        color: root.activeSection === modelData.id
                                            ? Colors.md3.secondary_container
                                            : (itemMouse.containsMouse ? Colors.md3.surface_container_highest : "transparent")

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 16
                                            anchors.rightMargin: 16
                                            spacing: 12

                                            Item {
                                                Layout.preferredWidth: 24
                                                Layout.preferredHeight: 24

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.icon
                                                    font.family: root.iconFont
                                                    font.pixelSize: 22
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    color: root.activeSection === modelData.id
                                                        ? Colors.md3.on_secondary_container
                                                        : Colors.md3.on_surface_variant
                                                }
                                            }

                                            Text {
                                                text: modelData.label
                                                font.pixelSize: 14
                                                font.weight: root.activeSection === modelData.id ? Font.DemiBold : Font.Medium
                                                color: root.activeSection === modelData.id
                                                    ? Colors.md3.on_secondary_container
                                                    : Colors.md3.on_surface_variant
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                            }

                                            Rectangle {
                                                visible: modelData.id === "updates" && root.updatesCount > 0
                                                height: 20
                                                width: Math.max(20, badgeText.implicitWidth + 10)
                                                radius: 10
                                                color: Colors.md3.error

                                                Text {
                                                    id: badgeText
                                                    anchors.centerIn: parent
                                                    text: root.updatesCount
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                    color: Colors.md3.on_error
                                                }
                                            }
                                        }
                                    }

                                    // Collapsed vertical rail item (56x32 pill indicator per M3 spec)
                                    ColumnLayout {
                                        visible: !root.railExpanded
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            width: 56
                                            height: 32
                                            radius: 16
                                            color: root.activeSection === modelData.id
                                                ? Colors.md3.secondary_container
                                                : (itemMouse.containsMouse ? Colors.md3.surface_container_highest : "transparent")

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.icon
                                                font.family: root.iconFont
                                                font.pixelSize: 22
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                color: root.activeSection === modelData.id
                                                    ? Colors.md3.on_secondary_container
                                                    : Colors.md3.on_surface_variant
                                            }
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: modelData.label
                                            font.pixelSize: 11
                                            font.weight: root.activeSection === modelData.id ? Font.DemiBold : Font.Medium
                                            color: root.activeSection === modelData.id
                                                ? Colors.md3.secondary
                                                : Colors.md3.on_surface_variant
                                        }
                                    }

                                    MouseArea {
                                        id: itemMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.loadCategory(modelData.id, modelData.label, modelData.query, modelData.isGroup)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // M3 Vertical Divider
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            color: Colors.md3.outline_variant
        }

        // Main Content Pane
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 24
            spacing: 16

            // Top App Bar row
            RowLayout {
                Layout.fillWidth: true
                spacing: 16

                Text {
                    text: root.activeSectionLabel()
                    font.pixelSize: 28
                    font.weight: Font.Normal
                    color: Colors.md3.on_surface
                }

                Item { Layout.fillWidth: true }

                // M3 Filled Button (Update All)
                Rectangle {
                    visible: root.activeSection === "updates"
                    height: 40
                    width: updateAllRow.implicitWidth + 32
                    radius: 20
                    color: Colors.md3.primary

                    RowLayout {
                        id: updateAllRow
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            text: "system_update_alt"
                            font.family: root.iconFont
                            font.pixelSize: 18
                            color: Colors.md3.on_primary
                        }

                        Text {
                            text: "Update All"
                            font.pixelSize: 14
                            font.weight: Font.Medium
                            color: Colors.md3.on_primary
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.runBackgroundAction("REPO", "update-all", "")
                    }
                }

                // M3 Search Bar (56dp height pill per M3 spec)
                Rectangle {
                    Layout.preferredWidth: 360
                    height: 52
                    radius: 26
                    color: Colors.md3.surface_container_high

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12

                        Item {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24

                            Text {
                                anchors.centerIn: parent
                                text: "search"
                                font.family: root.iconFont
                                font.pixelSize: 22
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                color: Colors.md3.on_surface_variant
                            }
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: Colors.md3.on_surface
                            font.pixelSize: 15
                            clip: true
                            onTextChanged: root.searchQuery = text
                            onAccepted: root.runSearch()

                            Text {
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                text: "Search Arch & AUR packages..."
                                color: Colors.md3.on_surface_variant
                                font.pixelSize: 15
                                visible: !searchInput.text && !searchInput.activeFocus
                            }
                        }

                        Item {
                            visible: searchInput.text !== ""
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24

                            Text {
                                anchors.centerIn: parent
                                text: "close"
                                font.family: root.iconFont
                                font.pixelSize: 20
                                color: Colors.md3.on_surface_variant
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    searchInput.text = ""
                                    pkgModel.clear()
                                }
                            }
                        }
                    }
                }
            }

            // M3 Filter Chips
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: root.activeSection !== "updates" && root.activeSection !== "installed"

                Repeater {
                    model: [
                        { id: "all",  label: "All",            icon: "apps" },
                        { id: "repo", label: "Official Repos", icon: "verified" },
                        { id: "aur",  label: "AUR",            icon: "extension" }
                    ]

                    delegate: Rectangle {
                        height: 32
                        width: chipRow.implicitWidth + 24
                        radius: 8
                        color: root.activeSource === modelData.id
                            ? Colors.md3.secondary_container
                            : "transparent"
                        border.width: root.activeSource === modelData.id ? 0 : 1
                        border.color: Colors.md3.outline

                        RowLayout {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: root.activeSource === modelData.id ? "check" : modelData.icon
                                font.family: root.iconFont
                                font.pixelSize: 16
                                color: root.activeSource === modelData.id
                                    ? Colors.md3.on_secondary_container
                                    : Colors.md3.on_surface_variant
                            }

                            Text {
                                text: modelData.label
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                color: root.activeSource === modelData.id
                                    ? Colors.md3.on_secondary_container
                                    : Colors.md3.on_surface_variant
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.activeSource = modelData.id
                                if (root.searchQuery.trim() !== "") root.runSearch()
                            }
                        }
                    }
                }
            }

            // Content Area
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Play Store-style MaterialShape Progress Indicator
                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 16
                    visible: root.isLoading

                    Item {
                        id: shapeRotator
                        Layout.alignment: Qt.AlignHCenter
                        width: 64
                        height: 64

                        Canvas {
                            id: shapeCanvas
                            anchors.fill: parent
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.reset()
                                var cx = width / 2
                                var cy = height / 2
                                var baseR = Math.min(width, height) * 0.39
                                var depth = baseR * (0.14 * (0.45 + 0.55 * root.shapePhase))
                                var steps = 120
                                var lobes = 8

                                ctx.beginPath()
                                for (var i = 0; i <= steps; i++) {
                                    var theta = (i / steps) * Math.PI * 2
                                    var r = baseR + Math.cos(theta * lobes) * depth
                                    var x = cx + Math.cos(theta) * r
                                    var y = cy + Math.sin(theta) * r
                                    if (i === 0) ctx.moveTo(x, y)
                                    else ctx.lineTo(x, y)
                                }
                                ctx.closePath()
                                ctx.fillStyle = Colors.md3.primary_container
                                ctx.fill()
                                ctx.lineWidth = 2.5
                                ctx.strokeStyle = Colors.md3.primary
                                ctx.stroke()
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "sync"
                            font.family: root.iconFont
                            font.pixelSize: 24
                            color: Colors.md3.on_primary_container
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.loadingLabel
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        color: Colors.md3.on_surface_variant
                    }
                }

                // Empty State
                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: !root.isLoading && pkgModel.count === 0

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.activeSection === "explore" ? "manage_search" : "inbox"
                        font.family: root.iconFont
                        font.pixelSize: 48
                        color: Colors.md3.outline
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.activeSection === "explore"
                            ? "Search for an app or pick a category"
                            : "No packages to display"
                        font.pixelSize: 16
                        color: Colors.md3.on_surface_variant
                    }
                }

                // M3 Outlined Package Cards
                ListView {
                    anchors.fill: parent
                    clip: true
                    spacing: 10
                    model: pkgModel
                    visible: !root.isLoading && pkgModel.count > 0

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 84
                        radius: 16
                        color: Colors.md3.surface_container_low
                        border.width: 1
                        border.color: Colors.md3.outline_variant

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 16

                            // Centered Material Icon badge for package source
                            Rectangle {
                                width: 48
                                height: 48
                                radius: 12
                                color: model.source === "AUR"
                                    ? Colors.md3.tertiary_container
                                    : Colors.md3.primary_container

                                Text {
                                    anchors.centerIn: parent
                                    text: model.source === "AUR"
                                        ? "extension"
                                        : model.source === "UPD"
                                            ? "update"
                                            : "package_2"
                                    font.family: root.iconFont
                                    font.pixelSize: 24
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    color: model.source === "AUR"
                                        ? Colors.md3.on_tertiary_container
                                        : Colors.md3.on_primary_container
                                }
                            }

                            // Package details
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    spacing: 8

                                    Text {
                                        text: model.name
                                        font.pixelSize: 16
                                        font.weight: Font.Medium
                                        color: Colors.md3.on_surface
                                    }

                                    Text {
                                        text: model.version
                                        font.pixelSize: 12
                                        color: Colors.md3.on_surface_variant
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: model.description
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                    color: Colors.md3.on_surface_variant
                                }
                            }

                            // M3 Action Button
                            Rectangle {
                                height: 40
                                width: btnRow.implicitWidth + 32
                                radius: 20
                                color: model.isUpdate
                                    ? Colors.md3.primary
                                    : model.installed
                                        ? Colors.md3.error_container
                                        : Colors.md3.primary

                                RowLayout {
                                    id: btnRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: model.isUpdate
                                            ? "upgrade"
                                            : model.installed
                                                ? "delete"
                                                : "download"
                                        font.family: root.iconFont
                                        font.pixelSize: 18
                                        color: model.isUpdate
                                            ? Colors.md3.on_primary
                                            : model.installed
                                                ? Colors.md3.on_error_container
                                                : Colors.md3.on_primary
                                    }

                                    Text {
                                        text: model.isUpdate
                                            ? "Update"
                                            : model.installed
                                                ? "Remove"
                                                : "Install"
                                        font.pixelSize: 14
                                        font.weight: Font.Medium
                                        color: model.isUpdate
                                            ? Colors.md3.on_primary
                                            : model.installed
                                                ? Colors.md3.on_error_container
                                                : Colors.md3.on_primary
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (model.isUpdate || !model.installed) {
                                            root.runBackgroundAction(model.source, "install", model.name)
                                        } else {
                                            root.runBackgroundAction(model.source, "remove", model.name)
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
}
