pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int cpuPercent: 0
    property int memPercent: 0
    property real memUsedGb: 0
    property real memTotalGb: 0

    property double _prevTotal: 0
    property double _prevIdle: 0

    Process {
        id: statsProc
        command: [
            "sh",
            "-c",
            "awk '/^cpu / {idle=$5+$6; total=$2+$3+$4+$5+$6+$7+$8; printf \"CPU %d %d\\n\", idle, total}' /proc/stat; "
            + "awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} END {printf \"MEM %d %d\\n\", t, a}' /proc/meminfo"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].trim().split(/\s+/);
                    if (parts[0] === "CPU" && parts.length >= 3) {
                        const idle = Number(parts[1]);
                        const total = Number(parts[2]);
                        if (root._prevTotal > 0 && total > root._prevTotal) {
                            const dTotal = total - root._prevTotal;
                            const dIdle = idle - root._prevIdle;
                            root.cpuPercent = Math.max(0, Math.min(100, Math.round((1 - dIdle / dTotal) * 100)));
                        }
                        root._prevIdle = idle;
                        root._prevTotal = total;
                    } else if (parts[0] === "MEM" && parts.length >= 3) {
                        const totalKb = Number(parts[1]);
                        const availKb = Number(parts[2]);
                        if (totalKb > 0) {
                            const usedKb = Math.max(0, totalKb - availKb);
                            root.memPercent = Math.round((usedKb / totalKb) * 100);
                            root.memUsedGb = Math.round((usedKb / 1048576) * 10) / 10;
                            root.memTotalGb = Math.round((totalKb / 1048576) * 10) / 10;
                        }
                    }
                }
            }
        }
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!statsProc.running)
                statsProc.running = true;
        }
    }
}
