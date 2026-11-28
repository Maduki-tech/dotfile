pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property bool powered: false
    property int connectedCount: 0

    readonly property string icon: {
        if (!available) return "";
        if (!powered) return "󰂲";
        if (connectedCount > 0) return "󰂱";
        return "";
    }

    readonly property string label: {
        if (!available) return "Unavailable";
        if (!powered) return "Off";
        if (connectedCount > 0) return connectedCount + " connected";
        return "On";
    }

    function refresh(): void {
        if (!pollProc.running)
            pollProc.running = true;
    }

    function togglePower(): void {
        if (!available) return;
        const next = powered ? "off" : "on";
        powered = !powered;
        toggleProc.command = ["bluetoothctl", "power", next];
        toggleProc.running = true;
    }

    Process {
        id: pollProc
        command: [
            "sh",
            "-c",
            "info=$(bluetoothctl show 2>/dev/null); "
            + "if [ -z \"$info\" ]; then echo 'NONE'; exit 0; fi; "
            + "pwr=$(printf '%s\\n' \"$info\" | awk '/Powered:/ {print $2; exit}'); "
            + "cnt=$(bluetoothctl devices Connected 2>/dev/null | wc -l); "
            + "printf '%s\\n%s\\n' \"$pwr\" \"$cnt\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if ((lines[0] || "") === "NONE" || lines[0] === "") {
                    root.available = false;
                    root.powered = false;
                    root.connectedCount = 0;
                    return;
                }
                root.available = true;
                root.powered = lines[0].trim() === "yes";
                root.connectedCount = parseInt((lines[1] || "0").trim(), 10) || 0;
            }
        }
    }

    Process {
        id: toggleProc
        onExited: root.refresh()
    }

    Timer {
        interval: 6000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
