pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string imagePath: ""
    property int revision: 0
    property bool showing: false
    property bool saved: false
    property bool hovered: false
    readonly property int autoHideMs: 7000

    function show(path: string): void {
        if (!path || path.length === 0)
            return;
        imagePath = path;
        revision += 1;
        saved = false;
        showing = true;
        hideTimer.interval = autoHideMs;
        if (!hovered)
            hideTimer.restart();
    }

    function dismiss(): void {
        hideTimer.stop();
        showing = false;
    }

    function setHovered(isHovered: bool): void {
        hovered = isHovered;
        if (isHovered) {
            hideTimer.stop();
        } else if (showing) {
            hideTimer.interval = saved ? 1800 : 3500;
            hideTimer.restart();
        }
    }

    function openEditor(): void {
        if (!imagePath)
            return;
        const target = imagePath;
        dismiss();
        editProc.command = [
            "bash", "-c",
            '"$HOME/.config/hypr/scripts/screenshot.sh" edit "$1" >/dev/null 2>&1 &',
            "_",
            target
        ];
        editProc.running = true;
    }

    function saveToDisk(): void {
        if (!imagePath || saved)
            return;
        const target = imagePath;
        saved = true;
        saveProc.command = [
            "bash", "-c",
            '"$HOME/.config/hypr/scripts/screenshot.sh" save "$1"',
            "_",
            target
        ];
        saveProc.running = true;
        if (!hovered) {
            hideTimer.interval = 1800;
            hideTimer.restart();
        }
    }

    Timer {
        id: hideTimer
        interval: root.autoHideMs
        onTriggered: root.showing = false
    }

    Process {
        id: editProc
    }

    Process {
        id: saveProc
    }
}
