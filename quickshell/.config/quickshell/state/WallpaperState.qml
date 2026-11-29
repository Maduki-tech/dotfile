pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool loading: false
    property string currentPath: ""
    property var wallpapers: []
    property var folders: []
    property bool _refreshAfterApply: false

    readonly property string scriptPath: Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper.sh"

    function refresh(): void {
        if (scanProc.running)
            return;
        root.loading = true;
        scanProc.running = true;
    }

    function setWallpaper(path: string, transition: string): void {
        if (!path)
            return;
        root.currentPath = path;
        root._refreshAfterApply = false;
        applyProc.running = false;
        applyProc.command = [root.scriptPath, "set", path, transition || "grow"];
        applyProc.running = true;
    }

    function nextWallpaper(): void {
        root._refreshAfterApply = true;
        applyProc.running = false;
        applyProc.command = [root.scriptPath, "next", "grow"];
        applyProc.running = true;
    }

    function randomWallpaper(): void {
        root._refreshAfterApply = true;
        applyProc.running = false;
        applyProc.command = [root.scriptPath, "random", "any"];
        applyProc.running = true;
    }

    Process {
        id: scanProc
        command: [
            "bash", "-c",
            "STATE_FILE=\"${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper/current\"; " +
            "[ -f \"$STATE_FILE\" ] && cat \"$STATE_FILE\" || echo ''; " +
            "echo '---WALLPAPERS---'; " +
            "for d in \"${WALLPAPER_DIR:-$HOME/.config/hypr/wallpapers}\" \"$HOME/Pictures/wallpapers\"; do " +
            "  [ -d \"$d\" ] || continue; " +
            "  find -L \"$d\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.avif' \\); " +
            "done | sort -u"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const parts = text.split("---WALLPAPERS---");
                if (parts.length < 2)
                    return;

                root.currentPath = parts[0].trim();
                const lines = parts[1].split("\n").map(l => l.trim()).filter(l => l.length > 0);

                const items = [];
                const folderSet = {};
                const folderList = [];

                for (let i = 0; i < lines.length; i++) {
                    const p = lines[i];
                    const segs = p.split("/");
                    const filename = segs[segs.length - 1] || p;
                    const parent = segs.length >= 2 ? segs[segs.length - 2] : "";
                    const folder = (parent === "wallpapers") ? "" : parent;
                    const dotIdx = filename.lastIndexOf(".");
                    const baseName = dotIdx > 0 ? filename.substring(0, dotIdx) : filename;

                    items.push({
                        path: p,
                        name: baseName,
                        folder: folder
                    });

                    if (folder !== "" && !folderSet[folder]) {
                        folderSet[folder] = true;
                        folderList.push(folder);
                    }
                }

                root.wallpapers = items;
                root.folders = folderList;
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                root.loading = false;
        }
    }

    Process {
        id: applyProc
        onExited: (code, status) => {
            if (root._refreshAfterApply) {
                root._refreshAfterApply = false;
                root.refresh();
            }
        }
    }

    Component.onCompleted: root.refresh()
}
