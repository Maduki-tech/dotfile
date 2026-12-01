pragma Singleton
import QtQuick

QtObject {
    id: root

    // Single-active-drawer invariant: "", "launcher", "clipboard", "keybinds", "skills", "dashboard", "media", "agentUsage", "docker", "notifications", "wallpaper", "network", "bluetooth", "audio", "power", "session", or "calendar"
    property string activeDrawer: ""

    readonly property bool isOpen: activeDrawer !== ""
    readonly property bool launcherOpen: activeDrawer === "launcher"
    readonly property bool clipboardOpen: activeDrawer === "clipboard"
    readonly property bool keybindsOpen: activeDrawer === "keybinds"
    readonly property bool skillsOpen: activeDrawer === "skills"
    readonly property bool dashboardOpen: activeDrawer === "dashboard"
    readonly property bool mediaOpen: activeDrawer === "media"
    readonly property bool agentUsageOpen: activeDrawer === "agentUsage"
    readonly property bool dockerOpen: activeDrawer === "docker"
    readonly property bool notificationsOpen: activeDrawer === "notifications"
    readonly property bool wallpaperOpen: activeDrawer === "wallpaper"
    readonly property bool networkOpen: activeDrawer === "network"
    readonly property bool bluetoothOpen: activeDrawer === "bluetooth"
    readonly property bool audioOpen: activeDrawer === "audio"
    readonly property bool powerOpen: activeDrawer === "power"
    readonly property bool sessionOpen: activeDrawer === "session"
    readonly property bool calendarOpen: activeDrawer === "calendar"

    function open(name: string): void {
        activeDrawer = name;
    }

    function close(): void {
        activeDrawer = "";
    }

    function toggle(name: string): void {
        activeDrawer = (activeDrawer === name) ? "" : name;
    }
}
