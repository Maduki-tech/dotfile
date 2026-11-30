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
        color: Theme.barBg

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

            MediaPill {
                anchors.verticalCenter: parent.verticalCenter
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

            // Docker containers trigger (left-click: drawer, right-click: LazyDocker)
            Rectangle {
                width: DockerState.runningCount > 0 ? dockerBtnRow.implicitWidth + 16 : 28
                height: 28
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: DrawerState.dockerOpen
                    ? Theme.accent
                    : (dockerMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Row {
                    id: dockerBtnRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: DrawerState.dockerOpen
                            ? Theme.accentText
                            : (DockerState.runningCount > 0
                                ? Theme.green
                                : (DockerState.pausedCount > 0 ? Theme.warning : Theme.subtext))
                    }

                    Text {
                        visible: DockerState.runningCount > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(DockerState.runningCount)
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        font.bold: true
                        color: DrawerState.dockerOpen ? Theme.accentText : Theme.green
                    }
                }

                MouseArea {
                    id: dockerMouse
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton)
                            DockerState.openLazyDocker();
                        else
                            DrawerState.toggle("docker");
                    }
                }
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

            // Notification center trigger (left-click: drawer, right-click: DND)
            Rectangle {
                width: 28
                height: 28
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: DrawerState.notificationsOpen
                    ? Theme.accent
                    : (notifMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Text {
                    anchors.centerIn: parent
                    text: NotificationState.dnd ? "󰂛" : "󰂚"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconMd
                    color: DrawerState.notificationsOpen
                        ? Theme.accentText
                        : (NotificationState.dnd
                            ? Theme.mauve
                            : (NotificationState.unreadCount > 0 ? Theme.accent : Theme.subtext))
                }

                Rectangle {
                    visible: NotificationState.unreadCount > 0 && !DrawerState.notificationsOpen
                    anchors {
                        top: parent.top
                        right: parent.right
                        topMargin: 2
                        rightMargin: 2
                    }
                    width: 8
                    height: 8
                    radius: Theme.radiusPill
                    color: Theme.accent
                    border.width: 1
                    border.color: Theme.barBg
                }

                MouseArea {
                    id: notifMouse
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton)
                            NotificationState.toggleDnd();
                        else
                            DrawerState.toggle("notifications");
                    }
                }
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
