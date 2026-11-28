import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../theme"
import "../state"
import "../components"

Item {
    id: root

    readonly property bool isOpen: DrawerState.bluetoothOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    onIsOpenChanged: {
        if (isOpen) {
            if (BluetoothState.powered)
                BluetoothState.setDiscovering(true);
        } else {
            if (BluetoothState.discovering)
                BluetoothState.setDiscovering(false);
        }
    }

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    readonly property real targetWidth: 388
    readonly property real targetHeight: contentCol.implicitHeight + Theme.padLg * 2
    readonly property real currentWidth: targetWidth * (0.52 + 0.48 * morphProgress)
    readonly property real currentHeight: targetHeight * morphProgress

    visible: animatingOrOpen
    width: targetWidth + Theme.filletRadius * 2
    height: Math.max(1, currentHeight)

    MorphSurface {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: root.currentWidth + Theme.filletRadius * 2
        height: Math.max(1, root.currentHeight)
        edge: "top"
        bodyWidth: root.currentWidth
        bodyHeight: root.currentHeight
        cornerRadius: Theme.radiusMorph
        filletRadius: Theme.filletRadius
        fillColor: Theme.mantle
        borderColor: Theme.morphBorder
    }

    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: root.currentWidth
        height: root.currentHeight
        clip: true

        // Absorb clicks inside the drawer so the backdrop doesn't close it
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: contentCol
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Theme.padLg
            }
            width: root.targetWidth - Theme.padLg * 2
            spacing: Theme.padMd
            opacity: Math.min(1, root.morphProgress * 1.45)

            // Header row
            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.padSm

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: BluetoothState.icon !== "" ? BluetoothState.icon : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: BluetoothState.powered ? Theme.accent : Theme.muted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Bluetooth"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontLg
                        font.bold: true
                        color: Theme.text
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.padSm

                    // Power toggle switch
                    Rectangle {
                        width: 42
                        height: 24
                        radius: Theme.radiusPill
                        anchors.verticalCenter: parent.verticalCenter
                        color: BluetoothState.powered ? Theme.accent : Theme.surface0
                        opacity: BluetoothState.available ? 1 : 0.45

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Rectangle {
                            width: 18
                            height: 18
                            radius: Theme.radiusPill
                            anchors.verticalCenter: parent.verticalCenter
                            x: BluetoothState.powered ? parent.width - width - 3 : 3
                            color: BluetoothState.powered ? Theme.accentText : Theme.subtext

                            Behavior on x {
                                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: BluetoothState.available
                            cursorShape: Qt.PointingHandCursor
                            onClicked: BluetoothState.togglePower()
                        }
                    }

                    // Scan toggle button
                    Rectangle {
                        width: 26
                        height: 26
                        radius: Theme.radiusPill
                        anchors.verticalCenter: parent.verticalCenter
                        color: BluetoothState.discovering
                            ? Theme.accent
                            : (scanMouse.containsMouse && BluetoothState.powered ? Theme.surface1 : Theme.surface0)
                        opacity: BluetoothState.powered ? 1 : 0.45

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSm
                            color: BluetoothState.discovering ? Theme.accentText : Theme.text
                        }

                        MouseArea {
                            id: scanMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: BluetoothState.powered
                            cursorShape: Qt.PointingHandCursor
                            onClicked: BluetoothState.toggleDiscovering()
                        }
                    }
                }
            }

            // Adapter unavailable state
            Rectangle {
                visible: !BluetoothState.available
                width: parent.width
                height: 64
                radius: Theme.radiusMd
                color: Theme.base

                Text {
                    anchors.centerIn: parent
                    text: "No Bluetooth adapter found"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSm
                    color: Theme.muted
                }
            }

            // Powered off state
            Rectangle {
                visible: BluetoothState.available && !BluetoothState.powered
                width: parent.width
                height: 76
                radius: Theme.radiusMd
                color: Theme.base

                Row {
                    anchors.centerIn: parent
                    spacing: Theme.padMd

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Bluetooth is off"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: Theme.muted
                    }

                    Rectangle {
                        width: turnOnText.implicitWidth + Theme.padMd * 2
                        height: 28
                        radius: Theme.radiusPill
                        color: turnOnMouse.containsMouse ? Theme.lavender : Theme.accent

                        Text {
                            id: turnOnText
                            anchors.centerIn: parent
                            text: "Turn on"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            font.bold: true
                            color: Theme.accentText
                        }

                        MouseArea {
                            id: turnOnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: BluetoothState.togglePower()
                        }
                    }
                }
            }

            // Connected devices section
            Column {
                visible: BluetoothState.powered && BluetoothState.connectedDevices.length > 0
                width: parent.width
                spacing: Theme.padXs

                Text {
                    text: "Connected"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: Theme.muted
                }

                Repeater {
                    model: BluetoothState.connectedDevices

                    Rectangle {
                        required property var modelData
                        readonly property bool busy: modelData.state === BluetoothDeviceState.Connecting
                            || modelData.state === BluetoothDeviceState.Disconnecting

                        width: contentCol.width
                        height: 48
                        radius: Theme.radiusMd
                        color: Theme.base
                        border.width: 1
                        border.color: modelData.connected ? Theme.accent : Theme.surface0

                        Item {
                            anchors {
                                fill: parent
                                leftMargin: Theme.padMd
                                rightMargin: Theme.padSm
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.right: disconnectBtn.left
                                anchors.rightMargin: Theme.padSm
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.padSm

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: BluetoothState.deviceIcon(modelData.icon)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.iconMd
                                    color: Theme.accent
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 28
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: BluetoothState.deviceLabel(modelData)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSm
                                        font.bold: true
                                        color: Theme.text
                                    }

                                    Text {
                                        text: {
                                            if (modelData.state === BluetoothDeviceState.Connecting)
                                                return "Connecting...";
                                            if (modelData.state === BluetoothDeviceState.Disconnecting)
                                                return "Disconnecting...";
                                            if (modelData.batteryAvailable)
                                                return "Connected · " + Math.round(modelData.battery * 100) + "%";
                                            return "Connected";
                                        }
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontXs
                                        color: modelData.connected ? Theme.green : Theme.warning
                                    }
                                }
                            }

                            Rectangle {
                                id: disconnectBtn
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: discLabel.implicitWidth + Theme.padMd * 2
                                height: 26
                                radius: Theme.radiusPill
                                color: discMouse.containsMouse ? Theme.surface1 : Theme.surface0
                                opacity: busy ? 0.5 : 1

                                Text {
                                    id: discLabel
                                    anchors.centerIn: parent
                                    text: "Disconnect"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: Theme.text
                                }

                                MouseArea {
                                    id: discMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !busy
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothState.disconnectDevice(modelData)
                                }
                            }
                        }
                    }
                }
            }

            // Paired devices section
            Column {
                visible: BluetoothState.powered && BluetoothState.pairedDevices.length > 0
                width: parent.width
                spacing: Theme.padXs

                Text {
                    text: "Paired"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: Theme.muted
                }

                Flickable {
                    width: parent.width
                    height: Math.min(pairedCol.implicitHeight, 196)
                    contentHeight: pairedCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: pairedCol
                        width: parent.width
                        spacing: Theme.padXs

                        Repeater {
                            model: BluetoothState.pairedDevices

                            Rectangle {
                                required property var modelData

                                width: pairedCol.width
                                height: 42
                                radius: Theme.radiusMd
                                color: pairedHover.containsMouse ? Theme.surface0 : Theme.base

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast }
                                }

                                MouseArea {
                                    id: pairedHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothState.connectDevice(modelData)
                                }

                                Item {
                                    anchors {
                                        fill: parent
                                        leftMargin: Theme.padMd
                                        rightMargin: Theme.padSm
                                    }

                                    Row {
                                        anchors.left: parent.left
                                        anchors.right: pairedActions.left
                                        anchors.rightMargin: Theme.padSm
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: Theme.padSm

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: BluetoothState.deviceIcon(modelData.icon)
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.iconSm
                                            color: Theme.subtext
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 24
                                            elide: Text.ElideRight
                                            text: BluetoothState.deviceLabel(modelData)
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSm
                                            color: Theme.text
                                        }
                                    }

                                    Row {
                                        id: pairedActions
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: Theme.padXs

                                        Rectangle {
                                            width: connLbl.implicitWidth + Theme.padSm * 2
                                            height: 24
                                            radius: Theme.radiusPill
                                            color: connMouse.containsMouse ? Theme.lavender : Theme.surface1

                                            Text {
                                                id: connLbl
                                                anchors.centerIn: parent
                                                text: "Connect"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontXs
                                                color: connMouse.containsMouse ? Theme.accentText : Theme.text
                                            }

                                            MouseArea {
                                                id: connMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: BluetoothState.connectDevice(modelData)
                                            }
                                        }

                                        Rectangle {
                                            width: 24
                                            height: 24
                                            radius: Theme.radiusPill
                                            color: forgetMouse.containsMouse ? Theme.urgent : Theme.surface1

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰆴"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSm
                                                color: forgetMouse.containsMouse ? Theme.accentText : Theme.muted
                                            }

                                            MouseArea {
                                                id: forgetMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: BluetoothState.forgetDevice(modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Available / discovered devices section
            Column {
                visible: BluetoothState.powered && (BluetoothState.discovering || BluetoothState.availableDevices.length > 0)
                width: parent.width
                spacing: Theme.padXs

                Item {
                    width: parent.width
                    height: 16

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Available"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        font.bold: true
                        color: Theme.muted
                    }

                    Text {
                        visible: BluetoothState.discovering
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Scanning..."
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.accent
                    }
                }

                Rectangle {
                    visible: BluetoothState.availableDevices.length === 0
                    width: parent.width
                    height: 40
                    radius: Theme.radiusMd
                    color: Theme.base

                    Text {
                        anchors.centerIn: parent
                        text: "Searching for nearby devices..."
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }
                }

                Flickable {
                    visible: BluetoothState.availableDevices.length > 0
                    width: parent.width
                    height: Math.min(availCol.implicitHeight, 180)
                    contentHeight: availCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: availCol
                        width: parent.width
                        spacing: Theme.padXs

                        Repeater {
                            model: BluetoothState.availableDevices

                            Rectangle {
                                required property var modelData

                                width: availCol.width
                                height: 40
                                radius: Theme.radiusMd
                                color: availHover.containsMouse ? Theme.surface0 : Theme.base

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast }
                                }

                                MouseArea {
                                    id: availHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothState.connectDevice(modelData)
                                }

                                Item {
                                    anchors {
                                        fill: parent
                                        leftMargin: Theme.padMd
                                        rightMargin: Theme.padSm
                                    }

                                    Row {
                                        anchors.left: parent.left
                                        anchors.right: pairBtn.left
                                        anchors.rightMargin: Theme.padSm
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: Theme.padSm

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: BluetoothState.deviceIcon(modelData.icon)
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.iconSm
                                            color: Theme.muted
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 24
                                            elide: Text.ElideRight
                                            text: BluetoothState.deviceLabel(modelData)
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSm
                                            color: Theme.text
                                        }
                                    }

                                    Rectangle {
                                        id: pairBtn
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: pairLbl.implicitWidth + Theme.padSm * 2
                                        height: 24
                                        radius: Theme.radiusPill
                                        color: pairMouse.containsMouse ? Theme.accent : Theme.surface1

                                        Text {
                                            id: pairLbl
                                            anchors.centerIn: parent
                                            text: modelData.pairing ? "Pairing..." : "Pair"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontXs
                                            color: pairMouse.containsMouse ? Theme.accentText : Theme.text
                                        }

                                        MouseArea {
                                            id: pairMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: !modelData.pairing
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: BluetoothState.connectDevice(modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Empty state when on, not scanning, and no devices exist
            Rectangle {
                visible: BluetoothState.powered
                    && !BluetoothState.discovering
                    && BluetoothState.connectedDevices.length === 0
                    && BluetoothState.pairedDevices.length === 0
                    && BluetoothState.availableDevices.length === 0
                width: parent.width
                height: 52
                radius: Theme.radiusMd
                color: Theme.base

                Text {
                    anchors.centerIn: parent
                    text: "No devices yet. Click scan to search."
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: Theme.muted
                }
            }
        }
    }
}
