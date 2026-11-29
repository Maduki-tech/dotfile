pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property var dev: UPower.displayDevice
    readonly property bool present: dev !== null && dev !== undefined && dev.isLaptopBattery
    readonly property int percent: present ? Math.round(dev.percentage * 100) : 100
    readonly property bool charging: present && dev.state === UPowerDeviceState.Charging
    readonly property bool plugged: present && (dev.state === UPowerDeviceState.FullyCharged || dev.state === UPowerDeviceState.PendingCharge)
    readonly property bool discharging: present && !charging && !plugged
    readonly property bool warning: discharging && percent <= 20 && percent > 10
    readonly property bool critical: discharging && percent <= 10

    readonly property string statusText: {
        if (!present) return "AC Power";
        if (charging) return "Charging";
        if (plugged) return "Plugged in";
        return "Discharging";
    }

    readonly property string timeRemainingText: {
        if (!present) return "";
        const secs = charging ? dev.timeToFull : dev.timeToEmpty;
        if (!secs || secs <= 0) return "";
        const totalMins = Math.round(secs / 60);
        const hrs = Math.floor(totalMins / 60);
        const mins = totalMins % 60;
        const suffix = charging ? "to full" : "left";
        if (hrs > 0) return hrs + "h " + mins + "m " + suffix;
        return mins + "m " + suffix;
    }

    readonly property string icon: {
        if (!present) return "";
        if (charging) return "󰂄";
        if (plugged) return "";
        if (percent <= 15) return "󰁺";
        if (percent <= 35) return "󰁼";
        if (percent <= 60) return "󰁾";
        if (percent <= 85) return "󰂀";
        return "󰁹";
    }

    readonly property int profile: PowerProfiles.profile
    readonly property bool hasPerformance: PowerProfiles.hasPerformanceProfile

    readonly property string profileLabel: {
        if (profile === PowerProfile.Performance) return "Performance";
        if (profile === PowerProfile.PowerSaver) return "Power Saver";
        return "Balanced";
    }

    readonly property string profileIcon: {
        if (profile === PowerProfile.Performance) return "󰓅";
        if (profile === PowerProfile.PowerSaver) return "󰌪";
        return "󰾅";
    }

    // Live power and hardware telemetry polled while the power drawer is open
    property real powerWatts: 0
    property int healthPercent: 0
    property int cycleCount: 0
    property string cpuEpp: ""
    property string platformProfile: ""
    property real cpuMaxGhz: 0
    property int gpuClockMhz: 0
    property int gpuBusyPercent: 0
    property int vramUsedMb: 0
    property int vramTotalMb: 0
    property bool conservationAvailable: false
    property bool conservationEnabled: false
    property string _conservationPath: ""

    function setProfile(targetProfile: int): void {
        PowerProfiles.profile = targetProfile;
        refreshTimer.restart();
    }

    function cycleProfile(): void {
        if (PowerProfiles.profile === PowerProfile.Balanced) {
            PowerProfiles.profile = hasPerformance ? PowerProfile.Performance : PowerProfile.PowerSaver;
        } else if (PowerProfiles.profile === PowerProfile.Performance) {
            PowerProfiles.profile = PowerProfile.PowerSaver;
        } else {
            PowerProfiles.profile = PowerProfile.Balanced;
        }
        refreshTimer.restart();
    }

    function refreshTelemetry(): void {
        if (!telemetryProc.running)
            telemetryProc.running = true;
    }

    function toggleConservationMode(): void {
        if (!conservationAvailable || _conservationPath === "" || conservationProc.running)
            return;
        const nextVal = conservationEnabled ? "0" : "1";
        conservationProc.command = [
            "pkexec",
            "sh",
            "-c",
            "printf '%s\\n' \"$1\" > \"$2\"",
            "sh",
            nextVal,
            _conservationPath
        ];
        conservationProc.running = true;
    }

    Process {
        id: telemetryProc
        command: [
            "sh",
            "-c",
            "epp=$(cat /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference 2>/dev/null); [ -n \"$epp\" ] && echo \"EPP $epp\"; "
            + "plat=$(cat /sys/firmware/acpi/platform_profile 2>/dev/null); [ -n \"$plat\" ] && echo \"PLAT $plat\"; "
            + "khz=$(sort -nr /sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq 2>/dev/null | head -n 1); [ -n \"$khz\" ] && echo \"CPUKHZ $khz\"; "
            + "for d in /sys/class/drm/card*/device; do "
            + "  if [ -r \"$d/pp_dpm_sclk\" ]; then "
            + "    awk '/\\*/ {gsub(/Mhz/, \"\", $2); print \"SCLK \" $2}' \"$d/pp_dpm_sclk\"; "
            + "    [ -r \"$d/gpu_busy_percent\" ] && echo \"GPUBUSY $(cat \"$d/gpu_busy_percent\")\"; "
            + "    [ -r \"$d/mem_info_vram_total\" ] && echo \"VRAM $(cat \"$d/mem_info_vram_used\" 2>/dev/null || echo 0) $(cat \"$d/mem_info_vram_total\")\"; "
            + "    break; "
            + "  fi; "
            + "done; "
            + "for b in /sys/class/power_supply/BAT*; do "
            + "  if [ -d \"$b\" ]; then "
            + "    echo \"BAT $(cat \"$b/power_now\" 2>/dev/null || echo 0) $(cat \"$b/energy_full\" 2>/dev/null || echo 0) $(cat \"$b/energy_full_design\" 2>/dev/null || echo 0) $(cat \"$b/cycle_count\" 2>/dev/null || echo 0)\"; "
            + "    break; "
            + "  fi; "
            + "done; "
            + "for c in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode; do "
            + "  if [ -r \"$c\" ]; then echo \"CONS $(cat \"$c\") $c\"; break; fi; "
            + "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].trim().split(/\s+/);
                    if (parts[0] === "EPP" && parts.length >= 2) {
                        root.cpuEpp = parts[1];
                    } else if (parts[0] === "PLAT" && parts.length >= 2) {
                        root.platformProfile = parts[1];
                    } else if (parts[0] === "CPUKHZ" && parts.length >= 2) {
                        root.cpuMaxGhz = Math.round((Number(parts[1]) / 1000000) * 100) / 100;
                    } else if (parts[0] === "SCLK" && parts.length >= 2) {
                        root.gpuClockMhz = Math.round(Number(parts[1]));
                    } else if (parts[0] === "GPUBUSY" && parts.length >= 2) {
                        root.gpuBusyPercent = Math.round(Number(parts[1]));
                    } else if (parts[0] === "VRAM" && parts.length >= 3) {
                        root.vramUsedMb = Math.round(Number(parts[1]) / 1048576);
                        root.vramTotalMb = Math.round(Number(parts[2]) / 1048576);
                    } else if (parts[0] === "BAT" && parts.length >= 5) {
                        const powerUw = Number(parts[1]);
                        const full = Number(parts[2]);
                        const design = Number(parts[3]);
                        const cycles = Number(parts[4]);
                        root.powerWatts = Math.round((powerUw / 1000000) * 10) / 10;
                        root.healthPercent = design > 0 ? Math.min(100, Math.round((full / design) * 100)) : 0;
                        root.cycleCount = cycles > 0 ? Math.round(cycles) : 0;
                    } else if (parts[0] === "CONS" && parts.length >= 3) {
                        root.conservationAvailable = true;
                        root.conservationEnabled = parts[1] === "1";
                        root._conservationPath = parts[2];
                    }
                }
            }
        }
    }

    Process {
        id: conservationProc
        onExited: root.refreshTelemetry()
    }

    Timer {
        id: refreshTimer
        interval: 250
        repeat: false
        onTriggered: root.refreshTelemetry()
    }

    Timer {
        interval: 3000
        running: DrawerState.powerOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshTelemetry()
    }
}
