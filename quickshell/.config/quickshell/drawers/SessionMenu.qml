import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"
import "../state"

Item {
    id: root

    visible: DrawerState.sessionOpen
    width: 210
    height: menuCol.implicitHeight + Theme.padLg * 2

    Process {
        id: actionProc
    }

    function runAction(cmd: var): void {
        DrawerState.close();
        actionProc.command = cmd;
        actionProc.running = true;
    }

    Rectangle {
        width: parent.width
        height: parent.height
        x: root.visible ? 0 : 24
        opacity: root.visible ? 1 : 0
        color: Theme.base
        topLeftRadius: Theme.radiusLg
        bottomLeftRadius: Theme.radiusLg
        topRightRadius: 0
        bottomRightRadius: 0
        border.width: 1
        border.color: Theme.surface1

        Behavior on x {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: menuCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Theme.padLg
            }
            spacing: Theme.padSm

            Text {
                text: "Session"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMd
                font.bold: true
                color: Theme.subtext
            }

            Repeater {
                model: [
                    { label: "Lock", icon: "󰌾", accent: Theme.accent, action: "lock" },
                    { label: "Suspend", icon: "󰤄", accent: Theme.lavender, action: "suspend" },
                    { label: "Reboot", icon: "󰜉", accent: Theme.warning, action: "reboot" },
                    { label: "Shutdown", icon: "⏻", accent: Theme.urgent, action: "shutdown" },
                    { label: "Logout", icon: "󰍃", accent: Theme.subtext, action: "logout" }
                ]

                Rectangle {
                    required property var modelData
                    width: menuCol.width
                    height: 42
                    radius: Theme.radiusMd
                    color: btnMouse.containsMouse ? Theme.surface0 : Theme.mantle
                    border.width: btnMouse.containsMouse ? 1 : 0
                    border.color: modelData.accent

                    Row {
                        anchors {
                            fill: parent
                            leftMargin: Theme.padMd
                            rightMargin: Theme.padMd
                        }
                        spacing: Theme.padMd

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.icon
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconMd
                            color: modelData.accent
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontMd
                            color: Theme.text
                        }
                    }

                    MouseArea {
                        id: btnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.action === "lock")
                                root.runAction(["sh", "-c", "command -v hyprlock >/dev/null && hyprlock || loginctl lock-session"]);
                            else if (modelData.action === "suspend")
                                root.runAction(["systemctl", "suspend"]);
                            else if (modelData.action === "reboot")
                                root.runAction(["systemctl", "reboot"]);
                            else if (modelData.action === "shutdown")
                                root.runAction(["systemctl", "poweroff"]);
                            else if (modelData.action === "logout") {
                                DrawerState.close();
                                Hyprland.dispatch("exit");
                            }
                        }
                    }
                }
            }
        }
    }
}
