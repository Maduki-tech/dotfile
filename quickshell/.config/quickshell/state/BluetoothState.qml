pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth

Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null && adapter !== undefined
    readonly property bool powered: available && adapter.enabled
    readonly property bool discovering: available && adapter.discovering
    readonly property bool discoverable: available && adapter.discoverable

    readonly property var allDevices: {
        if (!available || !Bluetooth.devices)
            return [];
        const vals = Bluetooth.devices.values;
        return vals ? vals : [];
    }

    readonly property var connectedDevices: {
        const out = [];
        for (let i = 0; i < allDevices.length; i++) {
            const d = allDevices[i];
            if (d && (d.connected || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting))
                out.push(d);
        }
        return out;
    }

    readonly property var pairedDevices: {
        const out = [];
        for (let i = 0; i < allDevices.length; i++) {
            const d = allDevices[i];
            if (d && (d.paired || d.bonded) && !d.connected && d.state !== BluetoothDeviceState.Connecting && d.state !== BluetoothDeviceState.Disconnecting)
                out.push(d);
        }
        return out;
    }

    readonly property var availableDevices: {
        const out = [];
        for (let i = 0; i < allDevices.length; i++) {
            const d = allDevices[i];
            if (!d || d.paired || d.bonded || d.connected)
                continue;
            const label = (d.name || d.deviceName || "").trim();
            if (label === "" || label === d.address)
                continue;
            out.push(d);
        }
        return out;
    }

    readonly property int connectedCount: {
        let count = 0;
        for (let i = 0; i < allDevices.length; i++) {
            if (allDevices[i] && allDevices[i].connected)
                count++;
        }
        return count;
    }

    readonly property string icon: {
        if (!available) return "";
        if (!powered) return "󰂲";
        if (connectedCount > 0) return "󰂱";
        return "";
    }

    readonly property string label: {
        if (!available) return "Unavailable";
        if (!powered) return "Off";
        if (connectedCount === 1) {
            for (let i = 0; i < allDevices.length; i++) {
                if (allDevices[i] && allDevices[i].connected)
                    return deviceLabel(allDevices[i]);
            }
        }
        if (connectedCount > 0) return connectedCount + " connected";
        return "On";
    }

    function deviceLabel(dev): string {
        if (!dev) return "Unknown";
        return dev.name || dev.deviceName || dev.address || "Unknown";
    }

    function deviceIcon(iconName: string): string {
        const name = (iconName || "").toLowerCase();
        if (name.indexOf("headset") !== -1) return "󰋎";
        if (name.indexOf("headphone") !== -1) return "󰋋";
        if (name.indexOf("audio") !== -1 || name.indexOf("speaker") !== -1) return "󰓃";
        if (name.indexOf("keyboard") !== -1) return "󰌌";
        if (name.indexOf("mouse") !== -1) return "󰍽";
        if (name.indexOf("gaming") !== -1 || name.indexOf("joystick") !== -1) return "󰊗";
        if (name.indexOf("phone") !== -1) return "󰏲";
        if (name.indexOf("computer") !== -1 || name.indexOf("laptop") !== -1) return "󰌢";
        if (name.indexOf("watch") !== -1) return "󰖉";
        return "";
    }

    function refresh(): void {
        // Native Quickshell.Bluetooth is reactive; nothing to poll.
    }

    function togglePower(): void {
        if (!available) return;
        adapter.enabled = !adapter.enabled;
    }

    function setDiscovering(active: bool): void {
        if (!available || !powered) return;
        adapter.discovering = active;
    }

    function toggleDiscovering(): void {
        if (!available || !powered) return;
        adapter.discovering = !adapter.discovering;
    }

    function connectDevice(dev): void {
        if (!dev) return;
        if (!dev.paired && !dev.bonded)
            dev.pair();
        else
            dev.connect();
    }

    function disconnectDevice(dev): void {
        if (!dev) return;
        dev.disconnect();
    }

    function forgetDevice(dev): void {
        if (!dev) return;
        dev.forget();
    }
}
