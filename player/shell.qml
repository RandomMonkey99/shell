//@ pragma AppId lyrics
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import M3Shapes
import "Colors.qml"

FloatingWindow {
    id: root
    title: "Live Lyrics"
    visible: true
    width: 440
    height: 520
    implicitWidth: 440
    implicitHeight: 520
    color: "transparent"
    onClosed: Qt.quit()

    // "any", "latin", "cjk", or "cyrillic"
    property string mainLanguageMode: "any"

    property var mediaPlayer: (Mpris.players && Mpris.players.values) ? (Mpris.players.values[0] ?? null) : null
    property string trackTitle: mediaPlayer ? (mediaPlayer.trackTitle || "") : ""
    property string trackArtist: mediaPlayer ? (mediaPlayer.trackArtist || "") : ""
    property string trackAlbum: mediaPlayer ? (mediaPlayer.trackAlbum || "") : ""
    property string artUrl: mediaPlayer ? (mediaPlayer.trackArtUrl || "") : ""
    property bool isPlaying: mediaPlayer ? Boolean(mediaPlayer.isPlaying) : false
    property real trackLengthSec: mediaPlayer ? Math.max(0, Number(mediaPlayer.length) || 0) : 0

    property var lyricLines: []
    property bool hasSyncedLyrics: false
    property int activeIndex: -1
    property string statusText: "Waiting for media..."
    property real livePositionSec: 0

    property string _lastTrackKey: ""
    property string _fetchBuffer: ""
    property string _fetchStage: "idle"
    property int _fetchGen: 0

    readonly property string trackKey: root.trackArtist.trim() + "||" + root.trackTitle.trim()

    function cleanTitle(raw) {
        return String(raw || "")
            .replace(/\s*[\(\[\{（【].*?[\)\]\}）】）]\s*/g, " ")
            .replace(/\s*-\s*(remaster(ed)?|live|radio edit|explicit|clean|feat\..*|ft\..*)$/i, "")
            .replace(/\s+/g, " ")
            .trim()
    }

    function cleanArtist(raw) {
        return String(raw || "")
            .split(/,|&|\bfeat\.?\b|\bft\.?\b|\bx\b/i)[0]
            .replace(/\s+/g, " ")
            .trim()
    }

    function isNoiseLine(text) {
        const trimmed = String(text || "").trim()
        if (!trimmed) return true
        if (/^[♪♫•·…\-—=*~]+$/.test(trimmed)) return true
        if (/^(translation|romanization|romaji|pinyin|lyrics by|produced by|instrumental)\b/i.test(trimmed)) return true
        if (/^[\(\[【（].*(translation|romanization|romaji|pinyin).*[\)\]】）]$/i.test(trimmed)) return true
        return false
    }

    function matchesLanguage(text) {
        if (root.mainLanguageMode === "any") return true
        const cleaned = String(text || "").replace(/[^\p{L}]/gu, "")
        if (!cleaned) return true

        if (root.mainLanguageMode === "latin") {
            const matches = cleaned.match(/\p{Script=Latin}/gu) || []
            return matches.length / cleaned.length >= 0.5
        }
        if (root.mainLanguageMode === "cjk") {
            const matches = cleaned.match(/[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}]/gu) || []
            return matches.length / cleaned.length >= 0.4
        }
        if (root.mainLanguageMode === "cyrillic") {
            const matches = cleaned.match(/\p{Script=Cyrillic}/gu) || []
            return matches.length / cleaned.length >= 0.5
        }
        return true
    }

    function filterLinesList(entries) {
        const base = entries.filter(item => !root.isNoiseLine(item.text))
        if (root.mainLanguageMode === "any") return base

        const filtered = base.filter(item => root.matchesLanguage(item.text))
        return filtered.length > 0 ? filtered : base
    }

    function parseLrc(lrcText) {
        const lines = String(lrcText || "").split(/\r?\n/)
        const rawEntries = []
        const timeTagRegex = /\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]/g

        for (let i = 0; i < lines.length; i++) {
            const rawLine = lines[i]
            timeTagRegex.lastIndex = 0
            const timestamps = []
            let match
            while ((match = timeTagRegex.exec(rawLine)) !== null) {
                const mins = parseInt(match[1], 10) || 0
                const secs = parseInt(match[2], 10) || 0
                const fracStr = match[3] || "0"
                const frac = parseInt(fracStr, 10) / Math.pow(10, fracStr.length)
                timestamps.push(mins * 60 + secs + frac)
            }

            const text = rawLine.replace(/\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]/g, "").trim()
            if (!text) continue

            if (timestamps.length > 0) {
                for (let t = 0; t < timestamps.length; t++) {
                    rawEntries.push({ time: timestamps[t], text: text })
                }
            } else {
                rawEntries.push({ time: -1, text: text })
            }
        }

        rawEntries.sort((a, b) => a.time - b.time)

        const deduped = []
        for (let i = 0; i < rawEntries.length; i++) {
            const entry = rawEntries[i]
            const prev = deduped.length > 0 ? deduped[deduped.length - 1] : null
            if (prev && prev.text.toLowerCase() === entry.text.toLowerCase() && Math.abs(prev.time - entry.time) < 0.35) {
                continue
            }
            if (prev && prev.time >= 0 && entry.time >= 0 && Math.abs(prev.time - entry.time) < 0.05) {
                continue
            }
            deduped.push(entry)
        }

        return root.filterLinesList(deduped)
    }

    function setPlainLyrics(rawText, sourceLabel) {
        if (!rawText || !String(rawText).trim()) return false
        const entries = String(rawText)
            .split(/\r?\n/)
            .map(l => l.trim())
            .filter(l => l.length > 0)
            .map(l => ({ time: -1, text: l }))

        const finalLines = root.filterLinesList(entries)
        if (finalLines.length > 0) {
            root.lyricLines = finalLines
            root.hasSyncedLyrics = false
            root.statusText = sourceLabel
            root.activeIndex = 0
            return true
        }
        return false
    }

    function applyLrclibRecord(data, labelSuffix) {
        if (!data) return false

        if (data.syncedLyrics && String(data.syncedLyrics).trim().length > 0) {
            const parsed = root.parseLrc(data.syncedLyrics)
            if (parsed.length > 0) {
                root.lyricLines = parsed
                root.hasSyncedLyrics = true
                root.statusText = "Synced (" + labelSuffix + ")"
                root.syncPositionFromPlayer()
                return true
            }
        }

        return root.setPlainLyrics(data.plainLyrics, "Plain (" + labelSuffix + ")")
    }

    function startCurl(url, stage, statusMsg, gen) {
        if (gen !== root._fetchGen) return
        root._fetchBuffer = ""
        root._fetchStage = stage
        root.statusText = statusMsg
        fetchProc.running = false
        fetchProc.command = [
            "curl",
            "-fsSL",
            "--connect-timeout",
            "4",
            "--max-time",
            "6",
            "-A",
            "QuickshellLiveLyrics/1.0",
            url
        ]
        fetchProc.running = true
    }

    function runLrclibSearch(gen) {
        if (gen !== root._fetchGen) return
        const title = cleanTitle(root.trackTitle)
        const artist = cleanArtist(root.trackArtist)
        const query = [title, artist].filter(Boolean).join(" ")
        if (!query) {
            root.statusText = "No lyrics found"
            return
        }
        const url = "https://lrclib.net/api/search?q=" + encodeURIComponent(query)
        startCurl(url, "lrclib_search", "Searching LRCLIB...", gen)
    }

    function runLyricsOvh(gen) {
        if (gen !== root._fetchGen) return
        const title = cleanTitle(root.trackTitle)
        const artist = cleanArtist(root.trackArtist)
        if (!title || !artist) {
            root.statusText = "No lyrics found"
            return
        }
        const url = "https://api.lyrics.ovh/v1/" + encodeURIComponent(artist) + "/" + encodeURIComponent(title)
        startCurl(url, "lyrics_ovh", "Trying lyrics.ovh...", gen)
    }

    function advanceFallback(gen) {
        if (gen !== root._fetchGen) return
        if (root._fetchStage === "lrclib_get") {
            root.runLrclibSearch(gen)
        } else if (root._fetchStage === "lrclib_search") {
            root.runLyricsOvh(gen)
        } else {
            root.statusText = "No lyrics found"
        }
    }

    function fetchLyrics() {
        root._fetchGen += 1
        const gen = root._fetchGen

        const title = cleanTitle(root.trackTitle)
        const artist = cleanArtist(root.trackArtist)

        root.lyricLines = []
        root.hasSyncedLyrics = false
        root.activeIndex = -1
        root._fetchBuffer = ""
        root._fetchStage = "idle"

        if (!title) {
            root.statusText = "No active track"
            return
        }

        const params = ["track_name=" + encodeURIComponent(title)]
        if (artist) params.push("artist_name=" + encodeURIComponent(artist))
        if (root.trackAlbum.trim()) params.push("album_name=" + encodeURIComponent(root.trackAlbum.trim()))
        if (root.trackLengthSec > 0) params.push("duration=" + Math.round(root.trackLengthSec))

        const url = "https://lrclib.net/api/get?" + params.join("&")
        startCurl(url, "lrclib_get", "Fetching lyrics...", gen)
    }

    function togglePlayback() {
        const p = root.mediaPlayer
        if (!p) return

        if (typeof p.togglePlaying === "function") {
            p.togglePlaying()
        } else if (root.isPlaying && typeof p.pause === "function") {
            p.pause()
        } else if (!root.isPlaying && typeof p.play === "function") {
            p.play()
        } else {
            p.isPlaying = !root.isPlaying
        }
    }

    function syncPositionFromPlayer() {
        if (!root.mediaPlayer) return
        const pos = Number(root.mediaPlayer.position)
        if (!isNaN(pos) && pos >= 0) {
            root.livePositionSec = pos
            root.updateActiveLine(root.livePositionSec)
        }
    }

    function updateActiveLine(posSec) {
        if (root.lyricLines.length === 0) return

        if (!root.hasSyncedLyrics) {
            if (root.activeIndex < 0) root.activeIndex = 0
            return
        }

        let idx = -1
        for (let i = 0; i < root.lyricLines.length; i++) {
            if (root.lyricLines[i].time <= posSec + 0.15) {
                idx = i
            } else {
                break
            }
        }

        if (idx !== root.activeIndex) {
            root.activeIndex = idx
            if (root.activeIndex >= 0 && lyricsView.count > 0) {
                lyricsView.positionViewAtIndex(root.activeIndex, ListView.Center)
            }
        }
    }

    onTrackKeyChanged: {
        if (trackKey === "||") {
            root._fetchGen += 1
            root._lastTrackKey = ""
            root.lyricLines = []
            root.hasSyncedLyrics = false
            root.activeIndex = -1
            root.livePositionSec = 0
            root.statusText = "Waiting for media..."
            return
        }
        if (trackKey !== root._lastTrackKey) {
            root._lastTrackKey = trackKey
            root.livePositionSec = 0
            root.fetchLyrics()
            root.syncPositionFromPlayer()
        }
    }

    onMediaPlayerChanged: root.syncPositionFromPlayer()
    onIsPlayingChanged: root.syncPositionFromPlayer()

    Connections {
        target: root.mediaPlayer
        ignoreUnknownSignals: true
        function onPositionChanged() {
            root.syncPositionFromPlayer()
        }
    }

    Component.onCompleted: {
        if (root.trackTitle) {
            root._lastTrackKey = root.trackKey
            root.fetchLyrics()
            root.syncPositionFromPlayer()
        }
    }

    Timer {
        id: advanceTimer
        interval: 100
        repeat: true
        running: root.visible && root.isPlaying && root.hasSyncedLyrics && root.lyricLines.length > 0
        onTriggered: {
            root.livePositionSec += interval / 1000.0
            root.updateActiveLine(root.livePositionSec)
        }
    }

    Timer {
        id: mprisPollTimer
        interval: 1500
        repeat: true
        running: root.visible && root.mediaPlayer !== null && root.isPlaying
        onTriggered: root.syncPositionFromPlayer()
    }

    Process {
        id: fetchProc
        running: false

        stdout: SplitParser {
            onRead: function(line) {
                root._fetchBuffer += line + "\n"
            }
        }

        onExited: function(exitCode) {
            const gen = root._fetchGen
            const stage = root._fetchStage
            const rawBody = root._fetchBuffer.trim()

            if (exitCode !== 0 || !rawBody) {
                root.advanceFallback(gen)
                return
            }

            try {
                const parsed = JSON.parse(rawBody)

                if (stage === "lyrics_ovh") {
                    if (parsed && typeof parsed.lyrics === "string" && root.setPlainLyrics(parsed.lyrics, "Plain (lyrics.ovh)")) {
                        return
                    }
                    root.statusText = "No lyrics found"
                    return
                }

                if (Array.isArray(parsed)) {
                    const syncedCandidate = parsed.find(item => item && item.syncedLyrics && String(item.syncedLyrics).trim().length > 0)
                    const plainCandidate = parsed.find(item => item && item.plainLyrics && String(item.plainLyrics).trim().length > 0)
                    const best = syncedCandidate || plainCandidate || parsed[0]

                    if (root.applyLrclibRecord(best, "LRCLIB search")) return
                    root.advanceFallback(gen)
                    return
                }

                if (root.applyLrclibRecord(parsed, "LRCLIB")) return
                root.advanceFallback(gen)
            } catch (e) {
                root.advanceFallback(gen)
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 0
        color: Colors.md3.surface_container
        border.width: 0

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 20
                color: Colors.md3.surface_container
                border.width: 0

                ListView {
                    id: lyricsView
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8
                    clip: true
                    model: root.lyricLines

                    delegate: Item {
                        required property int index
                        required property var modelData
                        readonly property bool isCurrent: index === root.activeIndex
                        readonly property bool isPast: root.hasSyncedLyrics && root.activeIndex >= 0 && index < root.activeIndex

                        width: lyricsView.width
                        height: lyricLabel.implicitHeight + 12

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: isCurrent ? Colors.md3.secondary_container : "transparent"
                            Behavior on color { ColorAnimation { duration: 180 } }
                        }

                        Text {
                            id: lyricLabel
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            text: modelData.text
                            wrapMode: Text.WordWrap
                            font.pixelSize: isCurrent ? 18 : 15
                            font.weight: isCurrent ? Font.Bold : Font.Normal
                            color: isCurrent
                                ? Colors.md3.on_secondary_container
                                : (isPast ? Colors.md3.on_surface_variant : Colors.md3.on_surface)
                            opacity: isCurrent ? 1.0 : (isPast ? 0.5 : 0.78)

                            Behavior on font.pixelSize { NumberAnimation { duration: 160 } }
                            Behavior on opacity { NumberAnimation { duration: 160 } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: root.hasSyncedLyrics && modelData.time >= 0 && root.mediaPlayer !== null
                            onClicked: {
                                root.livePositionSec = modelData.time
                                root.updateActiveLine(root.livePositionSec)
                                if (root.mediaPlayer && typeof root.mediaPlayer.seek === "function") {
                                    root.mediaPlayer.seek(modelData.time)
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.lyricLines.length === 0
                    text: root.statusText
                    color: Colors.md3.on_surface_variant
                    font.pixelSize: 14
                }
            }
        }
    }
}
