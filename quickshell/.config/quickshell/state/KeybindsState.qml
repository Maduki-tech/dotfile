pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool loading: false
    property string source: ""
    property var categories: ["All"]
    property var bindings: []

    function refresh(): void {
        if (parseProc.running)
            return;
        root.loading = true;
        parseProc.running = true;
    }

    function copyText(value: string): void {
        if (!value)
            return;
        copyProc.running = false;
        copyProc.command = ["bash", "-c", "printf '%s' \"$1\" | wl-copy", "_", value];
        copyProc.running = true;
    }

    Process {
        id: parseProc
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/parse-keybinds.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const raw = text.trim();
                if (!raw)
                    return;
                try {
                    const data = JSON.parse(raw);
                    root.source = data.source || "";
                    root.categories = data.categories || ["All"];
                    root.bindings = data.bindings || [];
                } catch (err) {
                    console.warn("KeybindsState: failed to parse keybinds:", err);
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                root.loading = false;
        }
    }

    Process {
        id: copyProc
    }

    Component.onCompleted: refresh()
}
