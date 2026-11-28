pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property var dev: UPower.displayDevice
    readonly property bool present: dev !== null && dev !== undefined && dev.isLaptopBattery
    readonly property int percent: present ? Math.round(dev.percentage * 100) : 100
    readonly property bool charging: present && dev.state === UPowerDeviceState.Charging
    readonly property bool plugged: present && (dev.state === UPowerDeviceState.FullyCharged || dev.state === UPowerDeviceState.PendingCharge)
    readonly property bool warning: present && !charging && !plugged && percent <= 20 && percent > 10
    readonly property bool critical: present && !charging && !plugged && percent <= 10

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

    function cycleProfile(): void {
        if (PowerProfiles.profile === PowerProfile.Balanced) {
            PowerProfiles.profile = hasPerformance ? PowerProfile.Performance : PowerProfile.PowerSaver;
        } else if (PowerProfiles.profile === PowerProfile.Performance) {
            PowerProfiles.profile = PowerProfile.PowerSaver;
        } else {
            PowerProfiles.profile = PowerProfile.Balanced;
        }
    }
}
