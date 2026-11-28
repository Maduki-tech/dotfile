import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"
import "../state"
import "../components"

Item {
    id: root

    readonly property bool isOpen: DrawerState.sessionOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    readonly property real targetWidth: 210
    readonly property real targetHeight: menuCol.implicitHeight + Theme.padLg * 2
    readonly property real currentWidth: targetWidth * morphProgress
    readonly property real currentHeight: targetHeight * (0.55 + 0.45 * morphProgress)

    visible: animatingOrOpen
    width: Math.max(1, currentWidth)
    height: targetHeight + Theme.filletRadius * 2

    Process {
        id: actionProc
    }

    function runAction(cmd: var): void {
        DrawerState.close();
        actionProc.command = cmd;
        actionProc.running = true;
    }

    MorphSurface {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(1, root.currentWidth)
        height: root.currentHeight + Theme.filletRadius * 2
        edge: "right"
        bodyWidth: root.currentWidth
        bodyHeight: root.currentHeight
        cornerRadius: Theme.radiusMorph
        filletRadius: Theme.filletRadius
        fillColor: Theme.mantle
        borderColor: Theme.morphBorder
    }

    Item {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: root.currentWidth
        height: root.currentHeight
        clip: true

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: menuCol
            anchors {
                left: parent.left
                leftMargin: Theme.padLg
                verticalCenter: parent.verticalCenter
            }
            width: root.targetWidth - Theme.padLg * 2
            spacing: Theme.padSm
            opacity: Math.min(1, root.morphProgress * 1.45)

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
                    color: btnMouse.containsMouse ? Theme.surface0 : Theme.base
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
