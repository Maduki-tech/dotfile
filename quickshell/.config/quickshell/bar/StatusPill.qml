import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "../theme"
import "../state"

Rectangle {
    id: root

    width: 30
    implicitHeight: col.implicitHeight + Theme.padSm * 2
    radius: Theme.radiusPill
    color: Theme.base
    border.width: 1
    border.color: Theme.surface0

    Column {
        id: col
        anchors.centerIn: parent
        spacing: 8

        // System tray icons
        Repeater {
            model: SystemTray.items

            Item {
                required property var modelData
                width: 18
                height: 18
                anchors.horizontalCenter: parent.horizontalCenter

                Image {
                    anchors.fill: parent
                    source: modelData.icon
                    sourceSize.width: 18
                    sourceSize.height: 18
                    smooth: true
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                            const pos = mapToItem(null, width, 0);
                            modelData.display(parent.Window.window, pos.x, pos.y);
                        } else {
                            modelData.activate();
                        }
                    }
                }
            }
        }

        // Network indicator
        Item {
            width: 24
            height: 20
            anchors.horizontalCenter: parent.horizontalCenter

            Text {
                anchors.centerIn: parent
                text: NetworkState.icon
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconSm
                color: NetworkState.connected ? Theme.text : Theme.muted
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: NetworkState.openTui()
            }
        }

        // Bluetooth indicator
        Item {
            visible: BluetoothState.available
            width: 24
            height: visible ? btCol.implicitHeight : 0
            anchors.horizontalCenter: parent.horizontalCenter

            Column {
                id: btCol
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 1

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: BluetoothState.icon
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSm
                    color: BluetoothState.connectedCount > 0
                        ? Theme.accent
                        : (BluetoothState.powered ? Theme.text : Theme.muted)
                }

                Text {
                    visible: BluetoothState.connectedCount > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: BluetoothState.connectedCount
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                    color: Theme.accent
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: DrawerState.toggle("dashboard")
            }
        }

        // PipeWire audio indicator (scroll to change volume, click to mute)
        Item {
            width: 24
            height: audioCol.implicitHeight
            anchors.horizontalCenter: parent.horizontalCenter

            Column {
                id: audioCol
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 1

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: AudioState.icon
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSm
                    color: AudioState.muted ? Theme.muted : Theme.text
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: AudioState.muted ? "M" : AudioState.percent
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                    color: AudioState.muted ? Theme.muted : Theme.subtext
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: AudioState.toggleMute()
                onWheel: wheel => {
                    if (wheel.angleDelta.y > 0)
                        AudioState.stepVolume(0.05);
                    else if (wheel.angleDelta.y < 0)
                        AudioState.stepVolume(-0.05);
                }
            }
        }

        // CPU usage indicator
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 1

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "󰍛"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconSm
                color: SystemMetricsState.cpuPercent >= 80 ? Theme.warning : Theme.subtext
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: SystemMetricsState.cpuPercent
                font.family: Theme.fontFamily
                font.pixelSize: 9
                color: SystemMetricsState.cpuPercent >= 80 ? Theme.warning : Theme.subtext
            }
        }

        // Battery indicator
        Column {
            visible: BatteryState.present
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 1

            readonly property color batColor: BatteryState.critical
                ? Theme.urgent
                : (BatteryState.warning
                    ? Theme.warning
                    : (BatteryState.charging ? Theme.green : Theme.text))

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: BatteryState.icon
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconSm
                color: parent.batColor
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: BatteryState.percent
                font.family: Theme.fontFamily
                font.pixelSize: 9
                color: parent.batColor
            }
        }
    }
}
