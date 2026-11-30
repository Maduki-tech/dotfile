import QtQuick
import Quickshell
import "../../theme"
import "../../state"

Column {
    id: root

    property bool active: false
    spacing: Theme.padMd

    onActiveChanged: {
        if (active)
            DockerState.refresh();
    }

    function stateColor(state: string): color {
        if (state === "running") return Theme.green;
        if (state === "paused" || state === "restarting") return Theme.warning;
        return Theme.muted;
    }

    function summaryText(): string {
        if (!DockerState.available) return "Offline";
        if (DockerState.runningCount > 0) return DockerState.runningCount + " running";
        if (DockerState.pausedCount > 0) return DockerState.pausedCount + " paused";
        if (DockerState.totalCount > 0) return DockerState.totalCount + " stopped";
        return "Idle";
    }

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
                text: ""
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconMd
                color: DockerState.runningCount > 0
                    ? Theme.green
                    : (DockerState.pausedCount > 0 ? Theme.warning : Theme.accent)
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Docker"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLg
                font.bold: true
                color: Theme.text
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                width: badgeText.implicitWidth + 12
                radius: Theme.radiusPill
                color: Theme.surface0

                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: root.summaryText()
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: DockerState.runningCount > 0
                        ? Theme.green
                        : (DockerState.pausedCount > 0 ? Theme.warning : Theme.subtext)
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Launch LazyDocker in Ghostty
            Rectangle {
                height: 26
                width: lazyRow.implicitWidth + 14
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: lazyMouse.containsMouse ? Theme.surface1 : Theme.surface0

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Row {
                    id: lazyRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: Theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "LazyDocker"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.text
                    }
                }

                MouseArea {
                    id: lazyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DockerState.openLazyDocker()
                }
            }

            // Refresh button
            Rectangle {
                width: 26
                height: 26
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: refreshMouse.containsMouse ? Theme.surface1 : Theme.surface0

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSm
                    color: DockerState.loading ? Theme.muted : Theme.text
                }

                MouseArea {
                    id: refreshMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DockerState.refresh()
                }
            }
        }
    }

    // Daemon error state
    Rectangle {
        visible: !DockerState.available
        width: parent.width
        implicitHeight: errCol.implicitHeight + Theme.padMd * 2
        radius: Theme.radiusMd
        color: Theme.base
        border.width: 1
        border.color: Theme.surface0

        Column {
            id: errCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Theme.padMd
            }
            spacing: 4

            Text {
                text: "Docker daemon unavailable"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMd
                font.bold: true
                color: Theme.urgent
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: DockerState.error !== "" ? DockerState.error : "Check that docker.service is running."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontXs
                color: Theme.subtext
            }
        }
    }

    // Empty state when no containers exist
    Rectangle {
        visible: DockerState.available && DockerState.totalCount === 0
        width: parent.width
        implicitHeight: emptyCol.implicitHeight + Theme.padLg * 2
        radius: Theme.radiusMd
        color: Theme.base
        border.width: 1
        border.color: Theme.surface0

        Column {
            id: emptyCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Theme.padLg
            }
            spacing: Theme.padSm

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ""
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconLg
                color: Theme.muted
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No containers yet"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontMd
                font.bold: true
                color: Theme.text
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Start a container or launch LazyDocker to manage images and compose stacks."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontXs
                color: Theme.subtext
            }
        }
    }

    // Subtle banner when containers exist but none are running
    Rectangle {
        visible: DockerState.available && DockerState.totalCount > 0 && DockerState.runningCount === 0
        width: parent.width
        height: 30
        radius: Theme.radiusSm
        color: Theme.base
        border.width: 1
        border.color: Theme.surface0

        Text {
            anchors.centerIn: parent
            text: "No running containers. Start one below."
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontXs
            color: Theme.subtext
        }
    }

    // Scrollable container list
    Flickable {
        visible: DockerState.available && DockerState.totalCount > 0
        width: parent.width
        height: Math.min(containerCol.implicitHeight, 340)
        contentWidth: width
        contentHeight: containerCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: containerCol
            width: parent.width
            spacing: Theme.padSm

            Repeater {
                model: DockerState.containers

                Rectangle {
                    id: containerCard
                    required property var modelData

                    readonly property bool isRunning: modelData.state === "running"
                    readonly property bool isPaused: modelData.state === "paused"
                    readonly property bool isBusy: DockerState.busyId === modelData.id

                    width: parent.width
                    height: 58
                    radius: Theme.radiusMd
                    color: Theme.base
                    border.width: 1
                    border.color: isRunning ? Theme.surface1 : Theme.surface0

                    // Status dot
                    Rectangle {
                        id: statusDot
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                            leftMargin: Theme.padMd
                        }
                        width: 8
                        height: 8
                        radius: Theme.radiusPill
                        color: root.stateColor(containerCard.modelData.state)
                    }

                    // Name, image, and status
                    Column {
                        anchors {
                            left: statusDot.right
                            right: actionRow.left
                            verticalCenter: parent.verticalCenter
                            leftMargin: Theme.padSm
                            rightMargin: Theme.padSm
                        }
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: containerCard.modelData.name
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontMd
                            font.bold: true
                            color: containerCard.isRunning ? Theme.text : Theme.subtext
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: containerCard.isBusy
                                ? (DockerState.busyAction + "...")
                                : (containerCard.modelData.image + " · " + containerCard.modelData.status)
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: containerCard.isBusy ? Theme.accent : Theme.muted
                        }
                    }

                    // Container action buttons
                    Row {
                        id: actionRow
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            rightMargin: Theme.padSm
                        }
                        spacing: 6
                        opacity: containerCard.isBusy ? 0.45 : 1

                        // Primary toggle: Pause (when running) / Unpause (when paused) / Start (when stopped)
                        Rectangle {
                            width: 28
                            height: 28
                            radius: Theme.radiusSm
                            color: primaryMouse.containsMouse && !containerCard.isBusy
                                ? Theme.surface1
                                : Theme.surface0

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: containerCard.isRunning ? "󰏤" : "󰐊"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSm
                                color: containerCard.isRunning ? Theme.warning : Theme.green
                            }

                            MouseArea {
                                id: primaryMouse
                                anchors.fill: parent
                                enabled: !containerCard.isBusy
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (containerCard.isRunning)
                                        DockerState.pauseContainer(containerCard.modelData.id);
                                    else if (containerCard.isPaused)
                                        DockerState.unpauseContainer(containerCard.modelData.id);
                                    else
                                        DockerState.startContainer(containerCard.modelData.id);
                                }
                            }
                        }

                        // Stop button (shown for running or paused containers)
                        Rectangle {
                            visible: containerCard.isRunning || containerCard.isPaused
                            width: 28
                            height: 28
                            radius: Theme.radiusSm
                            color: stopMouse.containsMouse && !containerCard.isBusy
                                ? Theme.surface1
                                : Theme.surface0

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "󰓛"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSm
                                color: Theme.urgent
                            }

                            MouseArea {
                                id: stopMouse
                                anchors.fill: parent
                                enabled: !containerCard.isBusy
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DockerState.stopContainer(containerCard.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
