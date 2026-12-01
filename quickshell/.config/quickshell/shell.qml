import QtQuick
import Quickshell
import Quickshell.Io
import "bar"
import "drawers"
import "osd"
import "notifications"
import "screenshot"
import "state"

ShellRoot {
    // Per-monitor top bar and subtle Caelestia screen frame
    Variants {
        model: Quickshell.screens
        ScreenFrame {}
    }

    Variants {
        model: Quickshell.screens
        ScreenBorder {}
    }

    // Shared Drawer host seam: bottom launcher, top dashboard, right session menu
    DrawerHost {}

    // Floating right-edge volume and brightness OSD pill
    OsdPill {}

    // Floating top-right notification toasts
    NotificationToasts {}

    // Floating bottom-right screenshot preview card
    ScreenshotPreview {}

    // Shell IPC seam for Hyprland keybinds and external triggers
    IpcHandler {
        target: "launcher"
        function toggle(): void { DrawerState.toggle("launcher"); }
        function open(): void { DrawerState.open("launcher"); }
        function close(): void { DrawerState.close(); }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void { DrawerState.toggle("clipboard"); }
        function open(): void { DrawerState.open("clipboard"); }
        function close(): void { DrawerState.close(); }
        function refresh(): void { ClipboardState.refresh(); }
        function wipe(): void { ClipboardState.wipe(); }
    }

    IpcHandler {
        target: "keybinds"
        function toggle(): void { DrawerState.toggle("keybinds"); }
        function open(): void { DrawerState.open("keybinds"); }
        function close(): void { DrawerState.close(); }
        function refresh(): void { KeybindsState.refresh(); }
    }

    IpcHandler {
        target: "skills"
        function toggle(): void { DrawerState.toggle("skills"); }
        function open(): void { DrawerState.open("skills"); }
        function close(): void { DrawerState.close(); }
        function refresh(): void { SkillsState.refresh(); }
    }

    IpcHandler {
        target: "dashboard"
        function toggle(): void { DrawerState.toggle("dashboard"); }
        function open(): void { DrawerState.open("dashboard"); }
        function close(): void { DrawerState.close(); }
    }

    IpcHandler {
        target: "media"
        function toggle(): void { DrawerState.toggle("media"); }
        function open(): void { DrawerState.open("media"); }
        function close(): void { DrawerState.close(); }
        function playPause(): void { MediaState.togglePlaying(); }
        function next(): void { MediaState.next(); }
        function previous(): void { MediaState.previous(); }
    }

    IpcHandler {
        target: "agentUsage"
        function toggle(): void { DrawerState.toggle("agentUsage"); }
        function open(): void { DrawerState.open("agentUsage"); }
        function close(): void { DrawerState.close(); }
        function refresh(): void { AgentUsageState.refresh(); }
    }

    IpcHandler {
        target: "calendar"
        function toggle(): void { DrawerState.toggle("calendar"); }
        function open(): void { DrawerState.open("calendar"); }
        function close(): void { DrawerState.close(); }
    }

    IpcHandler {
        target: "docker"
        function toggle(): void { DrawerState.toggle("docker"); }
        function open(): void { DrawerState.open("docker"); }
        function close(): void { DrawerState.close(); }
        function refresh(): void { DockerState.refresh(); }
        function lazydocker(): void { DockerState.openLazyDocker(); }
    }

    IpcHandler {
        target: "notifications"
        function toggle(): void { DrawerState.toggle("notifications"); }
        function open(): void { DrawerState.open("notifications"); }
        function close(): void { DrawerState.close(); }
        function toggleDnd(): void { NotificationState.toggleDnd(); }
        function clear(): void { NotificationState.clearHistory(); }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void { DrawerState.toggle("wallpaper"); }
        function open(): void { DrawerState.open("wallpaper"); }
        function close(): void { DrawerState.close(); }
        function next(): void { WallpaperState.nextWallpaper(); }
        function random(): void { WallpaperState.randomWallpaper(); }
        function refresh(): void { WallpaperState.refresh(); }
    }

    IpcHandler {
        target: "network"
        function toggle(): void { DrawerState.toggle("network"); }
        function open(): void { DrawerState.open("network"); }
        function close(): void { DrawerState.close(); }
        function rescan(): void { NetworkState.rescan(); }
    }

    IpcHandler {
        target: "bluetooth"
        function toggle(): void { DrawerState.toggle("bluetooth"); }
        function open(): void { DrawerState.open("bluetooth"); }
        function close(): void { DrawerState.close(); }
        function scan(): void { BluetoothState.toggleDiscovering(); }
    }

    IpcHandler {
        target: "audio"
        function toggle(): void { DrawerState.toggle("audio"); }
        function open(): void { DrawerState.open("audio"); }
        function close(): void { DrawerState.close(); }
    }

    IpcHandler {
        target: "power"
        function toggle(): void { DrawerState.toggle("power"); }
        function open(): void { DrawerState.open("power"); }
        function close(): void { DrawerState.close(); }
        function cycle(): void { BatteryState.cycleProfile(); }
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

    IpcHandler {
        target: "screenshot"
        function preview(path: string): void { ScreenshotState.show(path); }
        function dismiss(): void { ScreenshotState.dismiss(); }
        function edit(): void { ScreenshotState.openEditor(); }
        function save(): void { ScreenshotState.saveToDisk(); }
    }
}
