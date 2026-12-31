pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Increments every time the JSON file loads so bindings re-evaluate on new keys
    property int revision: 0
    property var data: ({})

    // Helper that safely reads any key (including nested paths like "bar.height")
    // and falls back cleanly if the key doesn't exist yet
    function get(path, fallback) {
        void(root.revision) // registers dependency on file reloads
        if (!root.data || !path) return fallback

        var parts = String(path).split(".")
        var cur = root.data
        for (var i = 0; i < parts.length; i++) {
            if (cur === undefined || cur === null || !(parts[i] in cur)) {
                return fallback
            }
            cur = cur[parts[i]]
        }
        return cur !== undefined ? cur : fallback
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/qs_settings.json"
        watchChanges: true

        onLoaded: {
            try {
                root.data = JSON.parse(text())
                root.revision += 1
                console.log(root.data.bar.height)
            } catch (e) {
                console.warn("Settings.qml JSON parse error:", e)
            }
        }

        onFileChanged: reload()
    }
}
