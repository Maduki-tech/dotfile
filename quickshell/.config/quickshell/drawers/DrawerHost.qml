import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../state"

PanelWindow {
    id: host

    visible: DrawerState.isOpen
        || launcher.animatingOrOpen
        || clipboardDrawer.animatingOrOpen
        || keybindsDrawer.animatingOrOpen
        || skillsDrawer.animatingOrOpen
        || dashboard.animatingOrOpen
        || mediaDrawer.animatingOrOpen
        || calendarDrawer.animatingOrOpen
        || agentUsage.animatingOrOpen
        || dockerDrawer.animatingOrOpen
        || notificationsDrawer.animatingOrOpen
        || wallpaperDrawer.animatingOrOpen
        || networkDrawer.animatingOrOpen
        || bluetoothDrawer.animatingOrOpen
        || audioDrawer.animatingOrOpen
        || powerDrawer.animatingOrOpen
        || sessionMenu.animatingOrOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell-drawer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: DrawerState.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Dimmed backdrop; clicking outside any drawer closes it
    Rectangle {
        anchors.fill: parent
        color: "#5511111b"
        opacity: DrawerState.isOpen ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        MouseArea {
            anchors.fill: parent
            enabled: DrawerState.isOpen
            onClicked: DrawerState.close()
        }
    }

    Item {
        id: focusScope
        anchors.fill: parent
        focus: DrawerState.isOpen && !DrawerState.launcherOpen && !DrawerState.clipboardOpen && !DrawerState.keybindsOpen && !DrawerState.skillsOpen && !DrawerState.networkOpen && !DrawerState.dashboardOpen && !DrawerState.wallpaperOpen && !DrawerState.calendarOpen
        Keys.onEscapePressed: DrawerState.close()
    }

    // Centered floating command palette: Raycast-style launcher
    Launcher {
        id: launcher
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.16)
    }

    // Centered floating palette: cliphist clipboard history picker
    ClipboardDrawer {
        id: clipboardDrawer
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.16)
    }

    // Centered floating palette: searchable Hyprland keybind cheatsheet
    KeybindsDrawer {
        id: keybindsDrawer
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.14)
    }

    // Centered floating palette: searchable agent skills cheatsheet
    SkillsDrawer {
        id: skillsDrawer
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.14)
    }

    // Top drawer: Caelestia-style morphing dashboard and quick settings
    Dashboard {
        id: dashboard
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Top drawer: MPRIS media player controls and scrub bar
    MediaDrawer {
        id: mediaDrawer
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Top drawer: month calendar under the clock
    CalendarDrawer {
        id: calendarDrawer
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Top-right drawer: agent quota and daily usage popup
    AgentUsageDrawer {
        id: agentUsage
        anchors {
            right: parent.right
            rightMargin: Theme.padSm
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Top-right drawer: Docker containers and LazyDocker trigger
    DockerDrawer {
        id: dockerDrawer
        anchors {
            right: parent.right
            rightMargin: Theme.padSm
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Top-right drawer: notification history and Do Not Disturb
    NotificationsDrawer {
        id: notificationsDrawer
        anchors {
            right: parent.right
            rightMargin: Theme.padSm
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Top-right drawer: Wi-Fi, Ethernet, and VPN manager
    NetworkDrawer {
        id: networkDrawer
        anchors {
            right: parent.right
            rightMargin: Theme.padSm
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Top-right drawer: Bluetooth power, paired devices, and discovery
    BluetoothDrawer {
        id: bluetoothDrawer
        anchors {
            right: parent.right
            rightMargin: Theme.padSm
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Top-right drawer: PipeWire output, input, and per-app sound controls
    AudioDrawer {
        id: audioDrawer
        anchors {
            right: parent.right
            rightMargin: Theme.padSm
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Top-right drawer: power profiles, battery health, and hardware telemetry
    PowerDrawer {
        id: powerDrawer
        anchors {
            right: parent.right
            rightMargin: Theme.padSm
            top: parent.top
            topMargin: Theme.barHeight - 1
        }
    }

    // Right drawer: Caelestia-style morphing session / power menu
    SessionMenu {
        id: sessionMenu
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right
            rightMargin: 0
        }
    }

    // Bottom drawer: Caelestia-style morphing wallpaper switcher strip
    WallpaperDrawer {
        id: wallpaperDrawer
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: Theme.frameThickness - 1
        }
    }
}
