import QtQuick
import Quickshell
import "../theme"
import "../state"
import "../components"

Item {
    id: root

    readonly property bool isOpen: DrawerState.agentUsageOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    onIsOpenChanged: {
        if (isOpen)
            AgentUsageState.refreshIfStale(60000);
    }

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    readonly property real targetWidth: 376
    readonly property real targetHeight: contentCol.implicitHeight + Theme.padLg * 2
    readonly property real currentWidth: targetWidth * (0.52 + 0.48 * morphProgress)
    readonly property real currentHeight: targetHeight * morphProgress

    visible: animatingOrOpen
    width: targetWidth + Theme.filletRadius * 2
    height: Math.max(1, currentHeight)

    function barColor(pct: int): color {
        if (pct >= 85) return Theme.urgent;
        if (pct >= 65) return Theme.warning;
        return Theme.accent;
    }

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
                        text: "󰚩"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: Theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Agent Usage"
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

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: AgentUsageState.loading
                            ? "Refreshing..."
                            : (AgentUsageState.fetchedAt ? AgentUsageState.fetchedAt : "")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }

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
                            color: AgentUsageState.loading ? Theme.muted : Theme.text
                        }

                        MouseArea {
                            id: refreshMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AgentUsageState.refresh()
                        }
                    }
                }
            }

            // Claude Code quota card
            Rectangle {
                width: parent.width
                implicitHeight: claudeCol.implicitHeight + Theme.padMd * 2
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: Theme.surface0

                Column {
                    id: claudeCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Theme.padMd
                    }
                    spacing: Theme.padSm

                    Item {
                        width: parent.width
                        height: 20

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                sourceSize.width: 32
                                sourceSize.height: 32
                                smooth: true
                                mipmap: true
                                source: Qt.resolvedUrl("../assets/claude.svg")
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Claude Code"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontMd
                                font.bold: true
                                color: "#fab387"
                            }
                        }

                        Text {
                            visible: !AgentUsageState.claude.available
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: AgentUsageState.loading && !AgentUsageState.hasData
                                ? "Loading..."
                                : (AgentUsageState.claude.error || "Unavailable")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.muted
                        }
                    }

                    Repeater {
                        model: AgentUsageState.claude.available ? AgentUsageState.claude.buckets : []

                        Column {
                            required property var modelData
                            width: claudeCol.width
                            spacing: 4

                            Item {
                                width: parent.width
                                height: 16

                                Text {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    color: Theme.subtext
                                }

                                Row {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: Theme.padSm

                                    Text {
                                        visible: !!modelData.resetIn
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "resets " + modelData.resetIn
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontXs
                                        color: Theme.muted
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.usedPercent + "%"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSm
                                        font.bold: true
                                        color: root.barColor(modelData.usedPercent)
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: Theme.radiusPill
                                color: Theme.surface0

                                Rectangle {
                                    width: Math.max(modelData.usedPercent > 0 ? 6 : 0, parent.width * (modelData.usedPercent / 100.0))
                                    height: parent.height
                                    radius: Theme.radiusPill
                                    color: root.barColor(modelData.usedPercent)

                                    Behavior on width {
                                        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Antigravity quota card
            Rectangle {
                width: parent.width
                implicitHeight: agyCol.implicitHeight + Theme.padMd * 2
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: Theme.surface0

                Column {
                    id: agyCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Theme.padMd
                    }
                    spacing: Theme.padSm

                    Item {
                        width: parent.width
                        height: 20

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                sourceSize.width: 32
                                sourceSize.height: 32
                                smooth: true
                                mipmap: true
                                source: Qt.resolvedUrl("../assets/gemini.svg")
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Antigravity"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontMd
                                font.bold: true
                                color: Theme.accent
                            }
                        }

                        Text {
                            visible: !AgentUsageState.antigravity.available
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: AgentUsageState.loading && !AgentUsageState.hasData
                                ? "Loading..."
                                : (AgentUsageState.antigravity.error || "Unavailable")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.muted
                        }
                    }

                    Repeater {
                        model: AgentUsageState.antigravity.available ? AgentUsageState.antigravity.groups : []

                        Column {
                            id: groupCol
                            required property var modelData
                            width: agyCol.width
                            spacing: 6

                            Row {
                                spacing: 6

                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 13
                                    height: 13
                                    sourceSize.width: 26
                                    sourceSize.height: 26
                                    smooth: true
                                    mipmap: true
                                    source: groupCol.modelData.name.toLowerCase().indexOf("claude") !== -1
                                        ? Qt.resolvedUrl("../assets/claude.svg")
                                        : Qt.resolvedUrl("../assets/gemini.svg")
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: groupCol.modelData.name
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    font.bold: true
                                    color: Theme.text
                                }
                            }

                            Repeater {
                                model: groupCol.modelData.buckets

                                Column {
                                    required property var modelData
                                    width: groupCol.width
                                    spacing: 4

                                    Item {
                                        width: parent.width
                                        height: 16

                                        Text {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.label
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSm
                                            color: Theme.subtext
                                        }

                                        Row {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Theme.padSm

                                            Text {
                                                visible: !!modelData.resetIn
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "resets " + modelData.resetIn
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontXs
                                                color: Theme.muted
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: modelData.usedPercent + "%"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSm
                                                font.bold: true
                                                color: root.barColor(modelData.usedPercent)
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 6
                                        radius: Theme.radiusPill
                                        color: Theme.surface0

                                        Rectangle {
                                            width: Math.max(modelData.usedPercent > 0 ? 6 : 0, parent.width * (modelData.usedPercent / 100.0))
                                            height: parent.height
                                            radius: Theme.radiusPill
                                            color: root.barColor(modelData.usedPercent)

                                            Behavior on width {
                                                NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Today's local Pi usage card
            Rectangle {
                width: parent.width
                implicitHeight: todayCol.implicitHeight + Theme.padMd * 2
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: Theme.surface0

                Column {
                    id: todayCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Theme.padMd
                    }
                    spacing: Theme.padSm

                    Item {
                        width: parent.width
                        height: 20

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                sourceSize.width: 32
                                sourceSize.height: 32
                                smooth: true
                                mipmap: true
                                source: Qt.resolvedUrl("../assets/pi.svg")
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Today (Pi)"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontMd
                                font.bold: true
                                color: Theme.green
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: AgentUsageState.today.available
                                ? AgentUsageState.formatCost(AgentUsageState.today.cost)
                                : "No logs"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontMd
                            font.bold: true
                            color: Theme.text
                        }
                    }

                    Row {
                        visible: AgentUsageState.today.available
                        spacing: Theme.padMd

                        Text {
                            text: AgentUsageState.formatTokens(AgentUsageState.today.tokens) + " tokens"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            color: Theme.subtext
                        }

                        Text {
                            text: AgentUsageState.today.requests + " requests"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            color: Theme.muted
                        }
                    }

                    Repeater {
                        model: AgentUsageState.today.available ? AgentUsageState.today.models : []

                        Item {
                            required property var modelData
                            width: todayCol.width
                            height: 18

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.model
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: Theme.subtext
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: AgentUsageState.formatTokens(modelData.tokens) + "  " + AgentUsageState.formatCost(modelData.cost)
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: Theme.muted
                            }
                        }
                    }
                }
            }
        }
    }
}
