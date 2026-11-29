import QtQuick
import Quickshell
import "../theme"
import "../state"

Rectangle {
    id: root

    implicitWidth: row.implicitWidth + Theme.padMd * 2
    height: 28
    radius: Theme.radiusPill
    color: Theme.barPillBg
    border.width: 1
    border.color: Theme.barBorder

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
                color: DrawerState.bluetoothOpen || BluetoothState.connectedCount > 0
                    ? Theme.accent
                    : (BluetoothState.powered ? Theme.text : Theme.muted)
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        BluetoothState.togglePower();
                    else
                        DrawerState.toggle("bluetooth");
                }
            }
        }

        // PipeWire audio indicator (click for sound popup, right-click to mute, scroll for volume)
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
                color: DrawerState.audioOpen
                    ? Theme.accent
                    : (AudioState.muted ? Theme.muted : Theme.text)
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        AudioState.toggleMute();
                    else
                        DrawerState.toggle("audio");
                }
                onWheel: wheel => {
                    if (wheel.angleDelta.y > 0)
                        AudioState.stepVolume(0.05);
                    else if (wheel.angleDelta.y < 0)
                        AudioState.stepVolume(-0.05);
                }
            }
        }

        // Battery and power profile indicator (click for power drawer, right-click to cycle profile)
        Item {
            width: powerText.implicitWidth
            height: 20
            anchors.verticalCenter: parent.verticalCenter

            Text {
                id: powerText
                anchors.centerIn: parent
                text: BatteryState.present
                    ? BatteryState.profileIcon + " " + BatteryState.percent + "% " + BatteryState.icon
                    : BatteryState.profileIcon
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMd
                color: DrawerState.powerOpen
                    ? Theme.accent
                    : (BatteryState.critical
                        ? Theme.urgent
                        : (BatteryState.warning
                            ? Theme.warning
                            : (BatteryState.charging ? Theme.green : Theme.text)))
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        BatteryState.cycleProfile();
                    else
                        DrawerState.toggle("power");
                }
            }
        }
    }
}
