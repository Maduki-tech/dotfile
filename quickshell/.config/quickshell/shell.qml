import QtQuick
import Quickshell
import Quickshell.Io
import "bar"
import "drawers"
import "osd"
import "notifications"
import "state"

ShellRoot {
    // Per-monitor Caelestia vertical left bar
    Variants {
        model: Quickshell.screens
        ScreenFrame {}
    }

    // Shared Drawer host seam: bottom launcher, top dashboard, right session menu
    DrawerHost {}

    // Floating right-edge volume and brightness OSD pill
    OsdPill {}

    // Floating top-right notification toasts
    NotificationToasts {}

    // Shell IPC seam for Hyprland keybinds and external triggers
    IpcHandler {
        target: "launcher"
        function toggle(): void { DrawerState.toggle("launcher"); }
        function open(): void { DrawerState.open("launcher"); }
        function close(): void { DrawerState.close(); }
    }

    IpcHandler {
        target: "dashboard"
        function toggle(): void { DrawerState.toggle("dashboard"); }
        function open(): void { DrawerState.open("dashboard"); }
        function close(): void { DrawerState.close(); }
    }

    IpcHandler {
        target: "session"
        function toggle(): void { DrawerState.toggle("session"); }
        function open(): void { DrawerState.open("session"); }
        function close(): void { DrawerState.close(); }
    }

    IpcHandler {
        target: "osd"
        function refreshBrightness(): void { BrightnessState.refresh(true); }
    }
}
