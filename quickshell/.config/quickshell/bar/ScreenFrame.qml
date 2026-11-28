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
        bottom: true
        left: true
    }

    implicitWidth: Theme.barWidth
    exclusiveZone: Theme.barWidth
    color: "transparent"

    WlrLayershell.namespace: "quickshell-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Docked vertical left bar matching Caelestia's framed look
    Rectangle {
        anchors.fill: parent
        color: Theme.mantle

        // Subtle right inner divider line
        Rectangle {
            anchors {
                top: parent.top
                bottom: parent.bottom
                right: parent.right
            }
            width: 1
            color: Theme.surface0
        }

        // Top zone: dashboard trigger + per-monitor workspaces
        Column {
            id: topZone
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Theme.padSm
            }
            spacing: Theme.padSm

            // Top dashboard button
            Rectangle {
                width: 30
                height: 30
                radius: Theme.radiusPill
                anchors.horizontalCenter: parent.horizontalCenter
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
                anchors.horizontalCenter: parent.horizontalCenter
                hyprMonitor: barWindow.hyprMonitor
            }
        }

        // Center zone: stacked vertical clock
        Clock {
            anchors.centerIn: parent
        }

        // Bottom zone: status pill + session menu button
        Column {
            id: bottomZone
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
                bottomMargin: Theme.padSm
            }
            spacing: Theme.padSm

            StatusPill {
                anchors.horizontalCenter: parent.horizontalCenter
            }

            // Bottom session / power menu trigger
            Rectangle {
                width: 30
                height: 30
                radius: Theme.radiusPill
                anchors.horizontalCenter: parent.horizontalCenter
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
