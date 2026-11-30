pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: true
    property bool loading: false
    property string error: ""
    property string busyId: ""
    property string busyAction: ""
    property var containers: []
    property double _lastFetchMs: 0

    readonly property int runningCount: {
        let count = 0;
        for (let i = 0; i < containers.length; i++) {
            if (containers[i].state === "running")
                count++;
        }
        return count;
    }

    readonly property int pausedCount: {
        let count = 0;
        for (let i = 0; i < containers.length; i++) {
            if (containers[i].state === "paused")
                count++;
        }
        return count;
    }

    readonly property int stoppedCount: containers.length - runningCount - pausedCount
    readonly property int totalCount: containers.length

    function _stateRank(state: string): int {
        if (state === "running") return 0;
        if (state === "restarting") return 1;
        if (state === "paused") return 2;
        return 3;
    }

    function refresh(): void {
        if (listProc.running)
            return;
        root.loading = true;
        listProc.running = true;
    }

    function refreshIfStale(maxAgeMs: int): void {
        const now = Date.now();
        if ((now - root._lastFetchMs) >= maxAgeMs)
            root.refresh();
    }

    function _runAction(action: string, containerId: string): void {
        if (!containerId || actionProc.running)
            return;
        root.busyId = containerId;
        root.busyAction = action;
        actionProc.command = ["docker", action, containerId];
        actionProc.running = true;
    }

    function startContainer(containerId: string): void {
        _runAction("start", containerId);
    }

    function stopContainer(containerId: string): void {
        _runAction("stop", containerId);
    }

    function pauseContainer(containerId: string): void {
        _runAction("pause", containerId);
    }

    function unpauseContainer(containerId: string): void {
        _runAction("unpause", containerId);
    }

    function restartContainer(containerId: string): void {
        _runAction("restart", containerId);
    }

    function openLazyDocker(): void {
        DrawerState.close();
        Quickshell.execDetached(["ghostty", "-e", "lazydocker"]);
    }

    Process {
        id: listProc
        command: ["docker", "ps", "-a", "--format", "json"]

        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                const parsed = [];
                if (raw !== "") {
                    const lines = raw.split("\n");
                    for (let i = 0; i < lines.length; i++) {
                        const line = lines[i].trim();
                        if (!line)
                            continue;
                        try {
                            const item = JSON.parse(line);
                            parsed.push({
                                id: item.ID || "",
                                name: (item.Names || item.ID || "unnamed").replace(/^\//, ""),
                                image: item.Image || "",
                                state: (item.State || "").toLowerCase(),
                                status: item.Status || "",
                                ports: item.Ports || ""
                            });
                        } catch (err) {
                            console.warn("DockerState: failed to parse line:", err);
                        }
                    }
                }
                parsed.sort((a, b) => {
                    const rankDiff = root._stateRank(a.state) - root._stateRank(b.state);
                    if (rankDiff !== 0)
                        return rankDiff;
                    return a.name.localeCompare(b.name);
                });
                root.containers = parsed;
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const errText = text.trim();
                if (errText !== "")
                    root.error = errText.split("\n")[0];
            }
        }

        onExited: (code, status) => {
            root.loading = false;
            root._lastFetchMs = Date.now();
            if (code === 0) {
                root.available = true;
                root.error = "";
            } else {
                root.available = false;
                root.containers = [];
                if (root.error === "")
                    root.error = "Docker daemon unavailable";
            }
        }
    }

    Process {
        id: actionProc
        onExited: (code, status) => {
            root.busyId = "";
            root.busyAction = "";
            root.refresh();
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
