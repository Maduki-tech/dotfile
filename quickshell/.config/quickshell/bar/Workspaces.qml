import QtQuick
import Quickshell.Hyprland
import "../theme"

Rectangle {
    id: root

    required property var hyprMonitor

    implicitWidth: wsRow.implicitWidth + Theme.padSm * 2
    height: 28
    radius: Theme.radiusPill
    color: Theme.base
    border.width: 1
    border.color: Theme.surface0

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0)
                Hyprland.dispatch("workspace m-1");
            else if (wheel.angleDelta.y < 0)
                Hyprland.dispatch("workspace m+1");
        }
    }

    Row {
        id: wsRow
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: Hyprland.workspaces

            Item {
                id: wsItem
                required property var modelData

                readonly property bool belongsHere: !root.hyprMonitor
                    || !modelData.monitor
                    || modelData.monitor === root.hyprMonitor
                readonly property bool isActive: modelData.active
                readonly property bool isUrgent: modelData.urgent

                visible: belongsHere && modelData.id > 0
                width: visible ? (isActive ? 28 : 14) : 0
                height: 20
                anchors.verticalCenter: parent.verticalCenter

                Behavior on width {
                    NumberAnimation {
                        duration: Theme.animNormal
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: isActive ? 26 : (wsMouse.containsMouse ? 12 : 8)
                    height: isActive ? 16 : (wsMouse.containsMouse ? 12 : 8)
                    radius: Theme.radiusPill
                    color: isUrgent
                        ? Theme.urgent
                        : (isActive
                            ? Theme.accent
                            : (wsMouse.containsMouse ? Theme.subtext : Theme.surface2))

                    Behavior on width {
                        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                    }
                    Behavior on height {
                        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: isActive
                        text: modelData.name
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        font.bold: true
                        color: Theme.accentText
                    }
                }

                MouseArea {
                    id: wsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: modelData.activate()
                }
            }
        }
    }
}
