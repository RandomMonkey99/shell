import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "Colors.qml"

Rectangle {
    id: sysRoot

    property string title: "System"
    property string diskPath: "/"
    property int pollIntervalMs: 2000

    property real cpuUsage: 0.0
    property real ramUsage: 0.0
    property string ramSummary: "0 / 0 GiB"
    property real diskUsage: 0.0
    property string diskSummary: "0 / 0 GiB"

    // Previous /proc/stat aggregate CPU counters for delta calculation
    property real prevTotal: 0
    property real prevIdle: 0

    implicitWidth: 280
    implicitHeight: 220
    radius: 24
    color: Colors.md3.surface_container

    function clampPct(val) {
        if (isNaN(val) || !isFinite(val)) {
            return 0;
        }
        return Math.max(0, Math.min(100, val));
    }

    function formatGib(bytes) {
        const gib = bytes / (1024 * 1024 * 1024);
        return gib < 10 ? gib.toFixed(1) : Math.round(gib).toString();
    }

    function parseCpuStat(raw) {
        const line = raw.trim().split("\n")[0] || "";
        const parts = line.trim().split(/\s+/);
        if (parts.length < 5 || parts[0] !== "cpu") {
            return;
        }

        const user = Number(parts[1]) || 0;
        const nice = Number(parts[2]) || 0;
        const system = Number(parts[3]) || 0;
        const idle = Number(parts[4]) || 0;
        const iowait = parts.length > 5 ? (Number(parts[5]) || 0) : 0;
        const irq = parts.length > 6 ? (Number(parts[6]) || 0) : 0;
        const softirq = parts.length > 7 ? (Number(parts[7]) || 0) : 0;
        const steal = parts.length > 8 ? (Number(parts[8]) || 0) : 0;

        const idleAll = idle + iowait;
        const totalAll = user + nice + system + idle + iowait + irq + softirq + steal;

        if (prevTotal > 0 && totalAll > prevTotal) {
            const deltaTotal = totalAll - prevTotal;
            const deltaIdle = idleAll - prevIdle;
            sysRoot.cpuUsage = clampPct(((deltaTotal - deltaIdle) / deltaTotal) * 100.0);
        }

        prevTotal = totalAll;
        prevIdle = idleAll;
    }

    function parseMemInfo(raw) {
        let memTotalKb = 0;
        let memAvailableKb = 0;

        const lines = raw.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line.startsWith("MemTotal:")) {
                memTotalKb = Number(line.replace(/[^0-9]/g, "")) || 0;
            } else if (line.startsWith("MemAvailable:")) {
                memAvailableKb = Number(line.replace(/[^0-9]/g, "")) || 0;
            }
        }

        if (memTotalKb > 0) {
            const usedKb = Math.max(0, memTotalKb - memAvailableKb);
            sysRoot.ramUsage = clampPct((usedKb / memTotalKb) * 100.0);
            sysRoot.ramSummary = formatGib(usedKb * 1024) + " / " + formatGib(memTotalKb * 1024) + " GiB";
        }
    }

    function parseDiskUsage(raw) {
        const lines = raw.trim().split("\n");
        if (lines.length < 2) {
            return;
        }
        const parts = lines[lines.length - 1].trim().split(/\s+/);
        if (parts.length < 4) {
            return;
        }

        const totalBytes = Number(parts[1]) || 0;
        const usedBytes = Number(parts[2]) || 0;
        if (totalBytes > 0) {
            sysRoot.diskUsage = clampPct((usedBytes / totalBytes) * 100.0);
            sysRoot.diskSummary = formatGib(usedBytes) + " / " + formatGib(totalBytes) + " GiB";
        }
    }

    function refreshStats() {
        if (!cpuProc.running) {
            cpuProc.running = true;
        }
        if (!memProc.running) {
            memProc.running = true;
        }
        if (!diskProc.running) {
            diskProc.running = true;
        }
    }

    Process {
        id: cpuProc
        command: ["head", "-n", "1", "/proc/stat"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: sysRoot.parseCpuStat(this.text)
        }
    }

    Process {
        id: memProc
        command: ["grep", "-E", "^(MemTotal|MemAvailable):", "/proc/meminfo"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: sysRoot.parseMemInfo(this.text)
        }
    }

    Process {
        id: diskProc
        command: ["df", "-B1", sysRoot.diskPath]
        running: false
        stdout: StdioCollector {
            onStreamFinished: sysRoot.parseDiskUsage(this.text)
        }
    }

    Timer {
        interval: sysRoot.pollIntervalMs
        running: true
        repeat: true
        onTriggered: sysRoot.refreshStats()
    }

    Component.onCompleted: {
        sysRoot.refreshStats();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: sysRoot.title
                color: Colors.md3.primary
                font.pixelSize: 17
                font.bold: true
                Layout.fillWidth: true
            }

            Text {
                text: sysRoot.diskPath
                color: Colors.md3.on_surface_variant
                font.pixelSize: 11
            }
        }

        // Metric row helper component
        component MetricBar: ColumnLayout {
            required property string label
            required property string detail
            required property real percentage
            required property color barColor

            Layout.fillWidth: true
            spacing: 5

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: label
                    color: Colors.md3.on_surface
                    font.pixelSize: 13
                    font.bold: true
                }

                Item {
                    Layout.fillWidth: true
                }

                Text {
                    text: detail + " (" + Math.round(percentage) + "%)"
                    color: Colors.md3.on_surface_variant
                    font.pixelSize: 11
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 10
                radius: 5
                color: Colors.md3.surface_container_high

                Rectangle {
                    width: parent.width * (percentage / 100.0)
                    height: parent.height
                    radius: 5
                    color: barColor

                    Behavior on width {
                        NumberAnimation {
                            duration: 300
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        }

        MetricBar {
            label: "CPU"
            detail: "Aggregate"
            percentage: sysRoot.cpuUsage
            barColor: Colors.md3.primary
        }

        MetricBar {
            label: "RAM"
            detail: sysRoot.ramSummary
            percentage: sysRoot.ramUsage
            barColor: Colors.md3.tertiary
        }

        MetricBar {
            label: "Disk"
            detail: sysRoot.diskSummary
            percentage: sysRoot.diskUsage
            barColor: Colors.md3.secondary
        }
    }
}
