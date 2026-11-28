pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    signal osdRequested(string icon, real ratio, string label)

    property bool available: false
    property int percent: 100
    property bool _initialized: false
    property int _pendingPercent: -1

    readonly property string icon: {
        if (percent < 30) return "󰃞";
        if (percent < 70) return "󰃟";
        return "󰃠";
    }

    function refresh(emitOsd: bool): void {
        readProc.emitOnFinish = emitOsd;
        if (!readProc.running)
            readProc.running = true;
    }

    function setPercent(nextPercent: int, emitOsd: bool): void {
        const clamped = Math.max(5, Math.min(100, nextPercent));
        percent = clamped;
        if (emitOsd)
            osdRequested(icon, clamped / 100.0, clamped + "%");
        if (setProc.running) {
            _pendingPercent = clamped;
            return;
        }
        setProc.command = ["brightnessctl", "set", clamped + "%"];
        setProc.running = true;
    }

    Process {
        id: readProc
        property bool emitOnFinish: false
        command: ["sh", "-c", "brightnessctl -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                const parsed = parseInt(raw, 10);
                if (!isNaN(parsed)) {
                    const changed = parsed !== root.percent;
                    root.available = true;
                    root.percent = parsed;
                    if ((readProc.emitOnFinish || (root._initialized && changed))) {
                        root.osdRequested(root.icon, parsed / 100.0, parsed + "%");
                    }
                    root._initialized = true;
                }
            }
        }
    }

    Process {
        id: setProc
        onExited: {
            if (root._pendingPercent >= 0) {
                const next = root._pendingPercent;
                root._pendingPercent = -1;
                setProc.command = ["brightnessctl", "set", next + "%"];
                setProc.running = true;
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh(false)
    }
}
