import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "../theme"
import "../state"

Rectangle {
    id: root

    implicitWidth: row.implicitWidth + Theme.padMd * 2
    height: 28
    radius: Theme.radiusPill
    color: Theme.base
    border.width: 1
    border.color: Theme.surface0

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 12

        // System tray icons
        Repeater {
            model: SystemTray.items

            Item {
                required property var modelData
                width: 16
                height: 16
                anchors.verticalCenter: parent.verticalCenter

                Image {
                    anchors.fill: parent
                    source: modelData.icon
                    sourceSize.width: 16
                    sourceSize.height: 16
                    smooth: true
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                            const pos = mapToItem(null, 0, height);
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
            width: netText.implicitWidth
            height: 20
            anchors.verticalCenter: parent.verticalCenter

            Text {
                id: netText
                anchors.centerIn: parent
                text: NetworkState.connectionType === "wifi" && NetworkState.ssid !== ""
                    ? NetworkState.icon + " " + NetworkState.ssid
                    : NetworkState.icon
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMd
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
            width: visible ? btText.implicitWidth : 0
            height: 20
            anchors.verticalCenter: parent.verticalCenter

            Text {
                id: btText
                anchors.centerIn: parent
                text: BluetoothState.connectedCount > 0
                    ? BluetoothState.icon + " " + BluetoothState.connectedCount
                    : BluetoothState.icon
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMd
                color: BluetoothState.connectedCount > 0
                    ? Theme.accent
                    : (BluetoothState.powered ? Theme.text : Theme.muted)
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: DrawerState.toggle("dashboard")
            }
        }

        // PipeWire audio indicator (scroll to change volume, click to mute)
        Item {
            width: audioText.implicitWidth
            height: 20
            anchors.verticalCenter: parent.verticalCenter

            Text {
                id: audioText
                anchors.centerIn: parent
                text: AudioState.muted
                    ? AudioState.icon
                    : AudioState.icon + " " + AudioState.percent + "%"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMd
                color: AudioState.muted ? Theme.muted : Theme.text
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
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰍛 " + SystemMetricsState.cpuPercent + "%"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontMd
            color: SystemMetricsState.cpuPercent >= 80 ? Theme.warning : Theme.text
        }

        // Battery indicator
        Text {
            visible: BatteryState.present
            anchors.verticalCenter: parent.verticalCenter
            text: BatteryState.percent + "% " + BatteryState.icon
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontMd
            color: BatteryState.critical
                ? Theme.urgent
                : (BatteryState.warning
                    ? Theme.warning
                    : (BatteryState.charging ? Theme.green : Theme.text))
        }
    }
}
