pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool wifiEnabled: true
    property string connectionType: "none"
    property string ssid: ""
    property string activeDevice: ""
    property int activeSignal: 0
    property string activeSecurity: ""
    property string activeBand: ""
    property string ipAddress: ""
    property string gateway: ""
    property string dns: ""

    property var devices: []
    property var networks: []
    property var vpnConnections: []

    property bool scanning: false
    property string busyTarget: ""
    property string errorMessage: ""
    property string statusNotice: ""

    readonly property bool connected: connectionType !== "none"

    function signalIcon(sig: int): string {
        if (sig >= 80) return "󰤨";
        if (sig >= 60) return "󰤥";
        if (sig >= 40) return "󰤢";
        if (sig >= 20) return "󰤟";
        return "󰤯";
    }

    function bandFromFreq(freqStr: string): string {
        const m = parseInt((freqStr || "").trim(), 10);
        if (isNaN(m) || m <= 0) return "";
        if (m >= 5900) return "6G";
        if (m >= 4900) return "5G";
        return "2.4G";
    }

    function splitNmcli(line: string): var {
        const out = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            const ch = line[i];
            if (ch === "\\" && i + 1 < line.length) {
                const next = line[i + 1];
                if (next === ":" || next === "\\") {
                    cur += next;
                    i++;
                    continue;
                }
            }
            if (ch === ":") {
                out.push(cur);
                cur = "";
            } else {
                cur += ch;
            }
        }
        out.push(cur);
        return out;
    }

    readonly property string icon: {
        if (connectionType === "ethernet") return "󰀂";
        if (connectionType === "wifi") return signalIcon(activeSignal > 0 ? activeSignal : 80);
        return "󰤮";
    }

    readonly property string label: {
        if (connectionType === "ethernet") return ssid !== "" ? ssid : "Ethernet";
        if (connectionType === "wifi") return ssid !== "" ? ssid : "Wi-Fi";
        return wifiEnabled ? "Disconnected" : "Wi-Fi Off";
    }

    function clearError(): void {
        errorMessage = "";
    }

    function flashNotice(msg: string): void {
        statusNotice = msg;
        noticeTimer.restart();
    }

    function refresh(): void {
        if (!pollProc.running)
            pollProc.running = true;
    }

    function refreshDetails(withRescan: bool): void {
        if (!detailProc.running)
            detailProc.running = true;
        if (withRescan && wifiEnabled && !rescanProc.running) {
            scanning = true;
            rescanProc.running = true;
        }
    }

    function rescan(): void {
        if (!wifiEnabled) return;
        errorMessage = "";
        if (!rescanProc.running) {
            scanning = true;
            rescanProc.running = true;
        }
    }

    function toggleWifi(): void {
        errorMessage = "";
        const next = wifiEnabled ? "off" : "on";
        wifiEnabled = !wifiEnabled;
        if (!wifiEnabled) {
            networks = [];
            scanning = false;
        }
        toggleProc.command = ["nmcli", "radio", "wifi", next];
        toggleProc.running = true;
    }

    function runAction(target: string, args: var, noticeOnSuccess: string): void {
        if (actionProc.running) return;
        errorMessage = "";
        busyTarget = target;
        actionProc.pendingNotice = noticeOnSuccess;
        actionProc.stderrText = "";
        actionProc.command = args;
        actionProc.running = true;
    }

    function connectWifi(targetSsid: string, password: string, isSaved: bool): void {
        if (!targetSsid) return;
        if (password && password.length > 0) {
            runAction(
                targetSsid,
                ["nmcli", "dev", "wifi", "connect", targetSsid, "password", password],
                "Connected to " + targetSsid
            );
        } else if (isSaved) {
            runAction(
                targetSsid,
                ["nmcli", "con", "up", "id", targetSsid],
                "Connected to " + targetSsid
            );
        } else {
            runAction(
                targetSsid,
                ["nmcli", "dev", "wifi", "connect", targetSsid],
                "Connected to " + targetSsid
            );
        }
    }

    function disconnectDevice(device: string): void {
        if (!device) return;
        runAction(device, ["nmcli", "dev", "disconnect", device], "Disconnected " + device);
    }

    function connectDevice(device: string): void {
        if (!device) return;
        runAction(device, ["nmcli", "dev", "connect", device], "Connected " + device);
    }

    function forgetNetwork(targetSsid: string): void {
        if (!targetSsid) return;
        runAction(targetSsid, ["nmcli", "con", "delete", "id", targetSsid], "Forgot " + targetSsid);
    }

    function toggleVpn(name: string, isActive: bool): void {
        if (!name) return;
        runAction(
            name,
            ["nmcli", "con", isActive ? "down" : "up", "id", name],
            (isActive ? "Disconnected " : "Connected ") + name
        );
    }

    function copyText(value: string): void {
        if (!value) return;
        copyProc.command = ["wl-copy", value];
        copyProc.running = true;
        flashNotice("Copied " + value);
    }

    function openTui(): void {
        tuiProc.running = true;
    }

    function applyDevices(devLines: var): void {
        const parsedDevs = [];
        let primaryType = "none";
        let primarySsid = "";
        let primaryDev = "";

        for (let i = 0; i < devLines.length; i++) {
            const line = devLines[i].trim();
            if (!line) continue;
            const p = splitNmcli(line);
            const dev = p[0] || "";
            const type = p[1] || "";
            const state = p[2] || "";
            const conn = p[3] || "";
            if (type === "loopback" || type === "wifi-p2p" || type === "bridge") continue;

            parsedDevs.push({
                device: dev,
                type: type,
                state: state,
                connection: conn,
                connected: state === "connected"
            });

            if (state === "connected") {
                if (type === "ethernet" && primaryType !== "ethernet") {
                    primaryType = "ethernet";
                    primarySsid = conn;
                    primaryDev = dev;
                } else if (type === "wifi" && primaryType === "none") {
                    primaryType = "wifi";
                    primarySsid = conn;
                    primaryDev = dev;
                }
            }
        }

        root.devices = parsedDevs;
        root.connectionType = primaryType;
        root.ssid = primarySsid;
        root.activeDevice = primaryDev;
        if (primaryType !== "wifi") {
            root.activeSignal = 0;
            root.activeSecurity = "";
            root.activeBand = "";
        }
    }

    Process {
        id: pollProc
        command: [
            "sh",
            "-c",
            "radio=$(nmcli radio wifi 2>/dev/null); "
            + "printf '===RADIO===\\n%s\\n===DEVICES===\\n' \"$radio\"; "
            + "nmcli -t -f DEVICE,TYPE,STATE,CONNECTION dev 2>/dev/null; "
            + "printf '===SIGNAL===\\n'; "
            + "nmcli -t -f IN-USE,SIGNAL dev wifi list --rescan no 2>/dev/null | grep '^\\*:' | head -n1"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                let section = "";
                const devLines = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (line === "===RADIO===" || line === "===DEVICES===" || line === "===SIGNAL===") {
                        section = line;
                        continue;
                    }
                    if (section === "===RADIO===" && line.trim() !== "") {
                        root.wifiEnabled = line.trim() === "enabled";
                    } else if (section === "===DEVICES===") {
                        devLines.push(line);
                    } else if (section === "===SIGNAL===" && line.trim() !== "") {
                        const parts = root.splitNmcli(line.trim());
                        const sig = parseInt(parts[1] || "0", 10);
                        if (!isNaN(sig)) root.activeSignal = sig;
                    }
                }
                root.applyDevices(devLines);
            }
        }
    }

    Process {
        id: detailProc
        command: [
            "sh",
            "-c",
            "radio=$(nmcli radio wifi 2>/dev/null); "
            + "printf '===RADIO===\\n%s\\n===DEVICES===\\n' \"$radio\"; "
            + "devs=$(nmcli -t -f DEVICE,TYPE,STATE,CONNECTION dev 2>/dev/null); "
            + "printf '%s\\n' \"$devs\"; "
            + "printf '===CONNS===\\n'; "
            + "nmcli -t -f NAME,TYPE,ACTIVE,DEVICE con show 2>/dev/null; "
            + "printf '===IP===\\n'; "
            + "primary=$(printf '%s\\n' \"$devs\" | awk -F: '$3==\"connected\" && ($2==\"ethernet\" || $2==\"wifi\") {print $1; exit}'); "
            + "if [ -n \"$primary\" ]; then nmcli -t -f IP4.ADDRESS,IP4.GATEWAY,IP4.DNS dev show \"$primary\" 2>/dev/null; fi; "
            + "printf '===WIFI===\\n'; "
            + "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY,FREQ dev wifi list --rescan no 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                let section = "";
                const devLines = [];
                const connLines = [];
                const ipLines = [];
                const wifiLines = [];

                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (line === "===RADIO===" || line === "===DEVICES===" || line === "===CONNS==="
                            || line === "===IP===" || line === "===WIFI===") {
                        section = line;
                        continue;
                    }
                    if (section === "===RADIO===" && line.trim() !== "") {
                        root.wifiEnabled = line.trim() === "enabled";
                    } else if (section === "===DEVICES===") {
                        devLines.push(line);
                    } else if (section === "===CONNS===") {
                        connLines.push(line);
                    } else if (section === "===IP===") {
                        ipLines.push(line);
                    } else if (section === "===WIFI===") {
                        wifiLines.push(line);
                    }
                }

                root.applyDevices(devLines);

                // Parse saved Wi-Fi SSIDs and VPN/WireGuard profiles
                const savedWifi = {};
                const vpns = [];
                for (let i = 0; i < connLines.length; i++) {
                    const line = connLines[i].trim();
                    if (!line) continue;
                    const p = root.splitNmcli(line);
                    const name = p[0] || "";
                    const type = p[1] || "";
                    const active = (p[2] || "") === "yes";
                    const dev = p[3] || "";
                    if (type === "802-11-wireless") {
                        savedWifi[name] = true;
                    } else if (type === "vpn" || type === "wireguard") {
                        vpns.push({
                            name: name,
                            type: type === "wireguard" ? "WireGuard" : "VPN",
                            active: active,
                            device: dev
                        });
                    }
                }
                vpns.sort((a, b) => (a.active === b.active ? a.name.localeCompare(b.name) : (a.active ? -1 : 1)));
                root.vpnConnections = vpns;

                // Parse IPv4 details for active primary device
                let ip = "";
                let gw = "";
                let dns = "";
                for (let i = 0; i < ipLines.length; i++) {
                    const line = ipLines[i].trim();
                    if (!line) continue;
                    const p = root.splitNmcli(line);
                    const key = p[0] || "";
                    const val = p.slice(1).join(":");
                    if (key.startsWith("IP4.ADDRESS") && ip === "") ip = val;
                    else if (key === "IP4.GATEWAY" && gw === "") gw = val;
                    else if (key.startsWith("IP4.DNS") && dns === "") dns = val;
                }
                root.ipAddress = ip;
                root.gateway = gw;
                root.dns = dns;

                // Deduplicate Wi-Fi APs by SSID, keeping active or strongest signal
                const bySsid = {};
                for (let i = 0; i < wifiLines.length; i++) {
                    const line = wifiLines[i];
                    if (!line.trim()) continue;
                    const p = root.splitNmcli(line);
                    const inUse = (p[0] || "").trim() === "*";
                    const ssidName = (p[1] || "").trim();
                    if (ssidName === "") continue;
                    const sig = parseInt(p[2] || "0", 10) || 0;
                    const sec = (p[3] || "").trim();
                    const freq = (p[4] || "").trim();
                    const band = root.bandFromFreq(freq);

                    const existing = bySsid[ssidName];
                    if (!existing || inUse || (!existing.active && sig > existing.signal)) {
                        bySsid[ssidName] = {
                            ssid: ssidName,
                            signal: sig,
                            security: sec === "--" ? "" : sec,
                            secured: sec !== "" && sec !== "--",
                            freq: freq,
                            band: band,
                            active: inUse,
                            saved: !!savedWifi[ssidName]
                        };
                    }
                }

                const list = [];
                const keys = Object.keys(bySsid);
                for (let i = 0; i < keys.length; i++) {
                    const item = bySsid[keys[i]];
                    if (item.active) {
                        root.activeSignal = item.signal;
                        root.activeSecurity = item.security;
                        root.activeBand = item.band;
                    }
                    list.push(item);
                }

                list.sort((a, b) => {
                    if (a.active !== b.active) return a.active ? -1 : 1;
                    if (a.saved !== b.saved) return a.saved ? -1 : 1;
                    return b.signal - a.signal;
                });

                root.networks = root.wifiEnabled ? list : [];
            }
        }
    }

    Process {
        id: rescanProc
        command: ["nmcli", "dev", "wifi", "rescan"]
        onExited: {
            root.scanning = false;
            root.refreshDetails(false);
        }
    }

    Process {
        id: toggleProc
        onExited: {
            root.refresh();
            root.refreshDetails(root.wifiEnabled);
        }
    }

    Process {
        id: actionProc
        property string pendingNotice: ""
        property string stderrText: ""

        stderr: StdioCollector {
            onStreamFinished: actionProc.stderrText = text.trim()
        }

        onExited: exitCode => {
            root.busyTarget = "";
            if (exitCode !== 0) {
                const msg = actionProc.stderrText !== ""
                    ? actionProc.stderrText.replace(/^Error:\s*/i, "")
                    : "Network action failed";
                root.errorMessage = msg;
            } else if (actionProc.pendingNotice !== "") {
                root.flashNotice(actionProc.pendingNotice);
            }
            root.refresh();
            root.refreshDetails(false);
        }
    }

    Process {
        id: copyProc
    }

    Process {
        id: tuiProc
        command: ["ghostty", "-e", "nmtui"]
    }

    Timer {
        id: noticeTimer
        interval: 2600
        repeat: false
        onTriggered: root.statusNotice = ""
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
