import QtQuick
import Quickshell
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

        // Network indicator
        Item {
            width: netText.implicitWidth
            height: 20
            anchors.verticalCenter: parent.verticalCenter

            Text {
                id: netText
                anchors.centerIn: parent
                text: NetworkState.icon
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMd
                color: DrawerState.networkOpen
                    ? Theme.accent
                    : (NetworkState.connected ? Theme.text : Theme.muted)
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: DrawerState.toggle("network")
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
