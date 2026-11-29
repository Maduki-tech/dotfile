pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool loading: false
    property string source: ""
    property var categories: ["All"]
    property var skills: []

    function refresh(): void {
        if (parseProc.running)
            return;
        root.loading = true;
        parseProc.running = true;
    }

    function openSkill(filePath: string): void {
        if (!filePath)
            return;
        openProc.running = false;
        openProc.command = [
            "bash", "-c",
            'setsid -f ghostty -e nvim "$1" >/dev/null 2>&1',
            "_",
            filePath
        ];
        openProc.running = true;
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
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/parse-skills.py"]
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
                    root.skills = data.skills || [];
                } catch (err) {
                    console.warn("SkillsState: failed to parse skills:", err);
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                root.loading = false;
        }
    }

    Process {
        id: openProc
    }

    Process {
        id: copyProc
    }

    Component.onCompleted: refresh()
}
