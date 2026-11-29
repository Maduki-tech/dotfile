import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../../theme"
import "../../state"

Column {
    id: root

    property bool active: false
    spacing: Theme.padMd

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
                text: BatteryState.profileIcon
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconMd
                color: BatteryState.profile === PowerProfile.Performance
                    ? Theme.warning
                    : (BatteryState.profile === PowerProfile.PowerSaver ? Theme.green : Theme.accent)
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Power"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLg
                font.bold: true
                color: Theme.text
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: statusPillText.implicitWidth + Theme.padMd * 2
            height: 24
            radius: Theme.radiusPill
            color: Theme.surface0

            Text {
                id: statusPillText
                anchors.centerIn: parent
                text: BatteryState.present
                    ? BatteryState.percent + "% · " + BatteryState.statusText
                    : BatteryState.statusText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontXs
                font.bold: true
                color: BatteryState.critical
                    ? Theme.urgent
                    : (BatteryState.warning
                        ? Theme.warning
                        : (BatteryState.charging ? Theme.green : Theme.accent))
            }
        }
    }

    // Power profile selector
    Column {
        width: parent.width
        spacing: Theme.padXs

        Text {
            text: "POWER PROFILE"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontXs
            font.bold: true
            color: Theme.muted
        }

        Row {
            width: parent.width
            spacing: Theme.padSm

            Repeater {
                model: BatteryState.hasPerformance
                    ? [
                        { id: PowerProfile.PowerSaver, label: "Saver", icon: "󰌪", activeColor: Theme.green },
                        { id: PowerProfile.Balanced, label: "Balanced", icon: "󰾅", activeColor: Theme.accent },
                        { id: PowerProfile.Performance, label: "Perform", icon: "󰓅", activeColor: Theme.warning }
                    ]
                    : [
                        { id: PowerProfile.PowerSaver, label: "Saver", icon: "󰌪", activeColor: Theme.green },
                        { id: PowerProfile.Balanced, label: "Balanced", icon: "󰾅", activeColor: Theme.accent }
                    ]

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool active: BatteryState.profile === modelData.id

                    width: (root.width - Theme.padSm * ((BatteryState.hasPerformance ? 3 : 2) - 1)) / (BatteryState.hasPerformance ? 3 : 2)
                    height: 54
                    radius: Theme.radiusMd
                    color: active
                        ? modelData.activeColor
                        : (profileMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.icon
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconMd
                            color: active ? Theme.accentText : Theme.text
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.label
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            font.bold: active
                            color: active ? Theme.accentText : Theme.subtext
                        }
                    }

                    MouseArea {
                        id: profileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BatteryState.setProfile(modelData.id)
                    }
                }
            }
        }
    }

    // Battery card
    Rectangle {
        visible: BatteryState.present
        width: parent.width
        height: batCol.implicitHeight + Theme.padMd * 2
        radius: Theme.radiusMd
        color: Theme.surface0

        Column {
            id: batCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Theme.padMd
            }
            spacing: Theme.padSm

            Item {
                width: parent.width
                height: 18

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.padXs

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: BatteryState.icon
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontMd
                        color: BatteryState.critical
                            ? Theme.urgent
                            : (BatteryState.warning
                                ? Theme.warning
                                : (BatteryState.charging ? Theme.green : Theme.accent))
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: BatteryState.percent + "%"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontMd
                        font.bold: true
                        color: Theme.text
                    }

                    Text {
                        visible: BatteryState.powerWatts > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "· " + BatteryState.powerWatts.toFixed(1) + " W"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: Theme.subtext
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: BatteryState.timeRemainingText !== ""
                    text: BatteryState.timeRemainingText
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: Theme.subtext
                }
            }

            // Battery fill bar
            Rectangle {
                width: parent.width
                height: 6
                radius: Theme.radiusPill
                color: Theme.surface1

                Rectangle {
                    width: Math.max(6, parent.width * Math.min(1, BatteryState.percent / 100))
                    height: parent.height
                    radius: Theme.radiusPill
                    color: BatteryState.critical
                        ? Theme.urgent
                        : (BatteryState.warning
                            ? Theme.warning
                            : (BatteryState.charging ? Theme.green : Theme.accent))

                    Behavior on width {
                        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                    }
                }
            }

            // Health and cycles metadata
            Item {
                width: parent.width
                height: 14
                visible: BatteryState.healthPercent > 0 || BatteryState.cycleCount > 0

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: BatteryState.healthPercent > 0 ? ("Health " + BatteryState.healthPercent + "%") : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: Theme.muted
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: BatteryState.cycleCount > 0 ? (BatteryState.cycleCount + " cycles") : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: Theme.muted
                }
            }
        }
    }

    // Hardware telemetry strip
    Row {
        width: parent.width
        spacing: Theme.padSm

        Rectangle {
            width: (parent.width - Theme.padSm) / 2
            height: 48
            radius: Theme.radiusMd
            color: Theme.surface0

            Column {
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: Theme.padMd
                    rightMargin: Theme.padMd
                }
                spacing: 2

                Text {
                    text: "CPU · " + (BatteryState.cpuMaxGhz > 0 ? BatteryState.cpuMaxGhz.toFixed(2) + " GHz" : "Active")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: Theme.text
                    elide: Text.ElideRight
                    width: parent.width
                }

                Text {
                    text: BatteryState.cpuEpp !== "" ? ("EPP " + BatteryState.cpuEpp) : (BatteryState.platformProfile || "amd-pstate")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: Theme.subtext
                    elide: Text.ElideRight
                    width: parent.width
                }
            }
        }

        Rectangle {
            width: (parent.width - Theme.padSm) / 2
            height: 48
            radius: Theme.radiusMd
            color: Theme.surface0

            Column {
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: Theme.padMd
                    rightMargin: Theme.padMd
                }
                spacing: 2

                Text {
                    text: "GPU · " + (BatteryState.gpuClockMhz > 0 ? BatteryState.gpuClockMhz + " MHz" : "Idle")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: Theme.text
                    elide: Text.ElideRight
                    width: parent.width
                }

                Text {
                    text: BatteryState.vramTotalMb > 0
                        ? ("VRAM " + BatteryState.vramUsedMb + "/" + BatteryState.vramTotalMb + " MB")
                        : ("Load " + BatteryState.gpuBusyPercent + "%")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: Theme.subtext
                    elide: Text.ElideRight
                    width: parent.width
                }
            }
        }
    }

    // Lenovo battery conservation toggle (caps charge at 80%)
    Rectangle {
        visible: BatteryState.conservationAvailable
        width: parent.width
        height: 46
        radius: Theme.radiusMd
        color: consMouse.containsMouse ? Theme.surface1 : Theme.surface0

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }

        Row {
            anchors {
                left: parent.left
                right: consSwitch.left
                verticalCenter: parent.verticalCenter
                leftMargin: Theme.padMd
                rightMargin: Theme.padSm
            }
            spacing: Theme.padSm

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰂂"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconMd
                color: BatteryState.conservationEnabled ? Theme.green : Theme.subtext
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 28

                Text {
                    text: "Battery conservation"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSm
                    font.bold: true
                    color: Theme.text
                    elide: Text.ElideRight
                    width: parent.width
                }

                Text {
                    text: BatteryState.conservationEnabled ? "Capped at 80% charge" : "Full 100% charge enabled"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: Theme.subtext
                    elide: Text.ElideRight
                    width: parent.width
                }
            }
        }

        Rectangle {
            id: consSwitch
            anchors {
                right: parent.right
                rightMargin: Theme.padMd
                verticalCenter: parent.verticalCenter
            }
            width: 36
            height: 20
            radius: Theme.radiusPill
            color: BatteryState.conservationEnabled ? Theme.green : Theme.surface2

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }

            Rectangle {
                width: 14
                height: 14
                radius: Theme.radiusPill
                y: 3
                x: BatteryState.conservationEnabled ? parent.width - width - 3 : 3
                color: Theme.crust

                Behavior on x {
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }
            }
        }

        MouseArea {
            id: consMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: BatteryState.toggleConservationMode()
        }
    }

    // Footer: quick access to session menu
    Item {
        width: parent.width
        height: 24

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "Right-click bar icon to cycle"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontXs
            color: Theme.muted
        }

        Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: sessionText.implicitWidth + Theme.padMd * 2
            height: 24
            radius: Theme.radiusPill
            color: sessionMouse.containsMouse ? Theme.surface1 : Theme.surface0

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }

            Text {
                id: sessionText
                anchors.centerIn: parent
                text: "󰐥 Session"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontXs
                color: Theme.subtext
            }

            MouseArea {
                id: sessionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: DrawerState.open("session")
            }
        }
    }
}
