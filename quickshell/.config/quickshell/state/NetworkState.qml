pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool wifiEnabled: true
    property string connectionType: "none"
    property string ssid: ""

    readonly property bool connected: connectionType !== "none"

    readonly property string icon: {
        if (connectionType === "ethernet") return "󰀂";
        if (connectionType === "wifi") return "󰤨";
        return "󰤮";
    }

    readonly property string label: {
        if (connectionType === "ethernet") return "Ethernet";
        if (connectionType === "wifi") return ssid !== "" ? ssid : "Wi-Fi";
        return wifiEnabled ? "Disconnected" : "Wi-Fi Off";
    }

    function refresh(): void {
        if (!pollProc.running)
            pollProc.running = true;
    }

    function toggleWifi(): void {
        const next = wifiEnabled ? "off" : "on";
        wifiEnabled = !wifiEnabled;
        toggleProc.command = ["nmcli", "radio", "wifi", next];
        toggleProc.running = true;
    }

    function openTui(): void {
        tuiProc.running = true;
    }

    Process {
        id: pollProc
        command: [
            "sh",
            "-c",
            "radio=$(nmcli radio wifi 2>/dev/null); "
            + "active=$(nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | grep ':connected:' | head -n1); "
            + "printf '%s\\n%s\\n' \"$radio\" \"$active\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.wifiEnabled = (lines[0] || "").trim() === "enabled";
                const active = (lines[1] || "").trim();
                if (active === "") {
                    root.connectionType = "none";
                    root.ssid = "";
                } else {
                    const parts = active.split(":");
                    const type = parts[0] || "";
                    const name = parts.slice(2).join(":");
                    if (type === "ethernet") {
                        root.connectionType = "ethernet";
                        root.ssid = name;
                    } else if (type === "wifi") {
                        root.connectionType = "wifi";
                        root.ssid = name;
                    } else {
                        root.connectionType = "none";
                        root.ssid = "";
                    }
                }
            }
        }
    }

    Process {
        id: toggleProc
        onExited: root.refresh()
    }

    Process {
        id: tuiProc
        command: ["ghostty", "-e", "nmtui"]
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
