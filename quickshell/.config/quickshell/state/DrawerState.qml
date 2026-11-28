pragma Singleton
import QtQuick

QtObject {
    id: root

    // Single-active-drawer invariant: "", "launcher", "dashboard", or "session"
    property string activeDrawer: ""

    readonly property bool isOpen: activeDrawer !== ""
    readonly property bool launcherOpen: activeDrawer === "launcher"
    readonly property bool dashboardOpen: activeDrawer === "dashboard"
    readonly property bool sessionOpen: activeDrawer === "session"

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
