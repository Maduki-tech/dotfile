import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../state"

PanelWindow {
    id: barWindow

    required property var modelData
    screen: modelData

    readonly property var hyprMonitor: Hyprland.monitorFor(screen)

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Theme.barHeight
    exclusiveZone: Theme.barHeight
    color: "transparent"

    WlrLayershell.namespace: "quickshell-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Docked horizontal top bar
    Rectangle {
        anchors.fill: parent
        color: Theme.mantle

        // Subtle bottom divider line
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 1
            color: Theme.surface0
        }

        // Left zone: dashboard trigger + per-monitor workspaces
        Row {
            id: leftZone
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
                leftMargin: Theme.padSm
            }
            spacing: Theme.padSm

            // Dashboard button
            Rectangle {
                width: 28
                height: 28
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: DrawerState.dashboardOpen
                    ? Theme.accent
                    : (dashMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰣇"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconMd
                    color: DrawerState.dashboardOpen ? Theme.accentText : Theme.accent
                }

                MouseArea {
                    id: dashMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DrawerState.toggle("dashboard")
                }
            }

            Workspaces {
                anchors.verticalCenter: parent.verticalCenter
                hyprMonitor: barWindow.hyprMonitor
            }
        }

        // Center zone: clock
        Clock {
            anchors.centerIn: parent
        }

        // Right zone: system tray + status pill + session menu button
        Row {
            id: rightZone
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
                rightMargin: Theme.padSm
            }
            spacing: Theme.padSm

            TrayPill {
                anchors.verticalCenter: parent.verticalCenter
                barWindow: barWindow
            }

            // Agent usage popup trigger
            Rectangle {
                width: 28
                height: 28
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: DrawerState.agentUsageOpen
                    ? Theme.accent
                    : (agentMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰚩"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconMd
                    color: DrawerState.agentUsageOpen
                        ? Theme.accentText
                        : (AgentUsageState.maxUsedPercent >= 90
                            ? Theme.urgent
                            : (AgentUsageState.maxUsedPercent >= 75
                                ? Theme.warning
                                : Theme.accent))
                }

                MouseArea {
                    id: agentMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DrawerState.toggle("agentUsage")
                }
            }

            StatusPill {
                anchors.verticalCenter: parent.verticalCenter
            }

            // Session / power menu trigger
            Rectangle {
                width: 28
                height: 28
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: DrawerState.sessionOpen
                    ? Theme.urgent
                    : (powerMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Text {
                    anchors.centerIn: parent
                    text: "⏻"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSm
                    color: DrawerState.sessionOpen ? Theme.accentText : Theme.urgent
                }

                MouseArea {
                    id: powerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DrawerState.toggle("session")
                }
            }
        }
    }
}
