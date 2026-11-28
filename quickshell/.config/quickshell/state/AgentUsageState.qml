pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool loading: false
    property bool hasData: false
    property string fetchedAt: ""
    property int maxUsedPercent: 0
    property var claude: ({ available: false, error: "", buckets: [] })
    property var antigravity: ({ available: false, error: "", groups: [] })
    property var today: ({ available: false, requests: 0, tokens: 0, cost: 0, models: [] })
    property double _lastFetchMs: 0

    function refresh(): void {
        if (usageProc.running)
            return;
        root.loading = true;
        usageProc.running = true;
    }

    function refreshIfStale(maxAgeMs: int): void {
        const now = Date.now();
        if (!root.hasData || (now - root._lastFetchMs) >= maxAgeMs)
            root.refresh();
    }

    function formatTokens(n: real): string {
        if (n >= 1e9) return (n / 1e9).toFixed(2) + "B";
        if (n >= 1e6) return (n / 1e6).toFixed(1) + "M";
        if (n >= 1e3) return (n / 1e3).toFixed(1) + "k";
        return String(Math.round(n));
    }

    function formatCost(n: real): string {
        if (n > 0 && n < 0.01) return "<$0.01";
        return "$" + Number(n).toFixed(2);
    }

    Process {
        id: usageProc
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/agent-usage.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const raw = text.trim();
                if (!raw)
                    return;
                try {
                    const data = JSON.parse(raw);
                    root.fetchedAt = data.fetchedAt || "";
                    root.maxUsedPercent = data.maxUsedPercent || 0;
                    root.claude = data.claude || { available: false, error: "", buckets: [] };
                    root.antigravity = data.antigravity || { available: false, error: "", groups: [] };
                    root.today = data.today || { available: false, requests: 0, tokens: 0, cost: 0, models: [] };
                    root.hasData = true;
                    root._lastFetchMs = Date.now();
                } catch (err) {
                    console.warn("AgentUsageState: failed to parse output:", err);
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                root.loading = false;
        }
    }

    Timer {
        interval: 900000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
