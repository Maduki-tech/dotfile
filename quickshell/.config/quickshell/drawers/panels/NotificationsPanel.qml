import QtQuick
import Quickshell
import "../../theme"
import "../../state"

Column {
    id: root

    property bool active: false
    property real nowMs: Date.now()
    spacing: Theme.padMd

    onActiveChanged: {
        if (active) {
            root.nowMs = Date.now();
            NotificationState.markAllRead();
        }
    }

    Timer {
        running: root.active
        interval: 30000
        repeat: true
        onTriggered: root.nowMs = Date.now()
    }

    function formatAge(tsMs: real, now: real): string {
        const diffSec = Math.max(0, Math.floor((now - tsMs) / 1000));
        if (diffSec < 45)
            return "now";
        if (diffSec < 3600)
            return Math.floor(diffSec / 60) + "m ago";
        if (diffSec < 86400)
            return Math.floor(diffSec / 3600) + "h ago";
        return Math.floor(diffSec / 86400) + "d ago";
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
                text: NotificationState.dnd ? "󰂛" : "󰂚"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconMd
                color: NotificationState.dnd ? Theme.mauve : Theme.accent
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Notifications"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLg
                font.bold: true
                color: Theme.text
            }

            Rectangle {
                visible: NotificationState.historyCount > 0
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(20, countText.implicitWidth + 10)
                height: 18
                radius: Theme.radiusPill
                color: Theme.surface0

                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: NotificationState.historyCount.toString()
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: Theme.subtext
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.padXs

            // Do Not Disturb toggle pill
            Rectangle {
                height: 24
                width: dndRow.implicitWidth + 14
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: NotificationState.dnd
                    ? Theme.mauve
                    : (dndMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Row {
                    id: dndRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰂛"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: NotificationState.dnd ? Theme.accentText : Theme.subtext
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "DND"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        font.bold: true
                        color: NotificationState.dnd ? Theme.accentText : Theme.subtext
                    }
                }

                MouseArea {
                    id: dndMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotificationState.toggleDnd()
                }
            }

            // Clear all button
            Rectangle {
                readonly property bool hasItems: NotificationState.historyCount > 0
                height: 24
                width: clearText.implicitWidth + 14
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: hasItems && clearMouse.containsMouse ? Theme.surface1 : Theme.surface0
                opacity: hasItems ? 1.0 : 0.45

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Text {
                    id: clearText
                    anchors.centerIn: parent
                    text: "Clear"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: parent.hasItems ? Theme.text : Theme.muted
                }

                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    enabled: parent.hasItems
                    hoverEnabled: true
                    cursorShape: parent.hasItems ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: NotificationState.clearHistory()
                }
            }
        }
    }

    // Empty state
    Rectangle {
        visible: NotificationState.historyCount === 0
        width: parent.width
        height: 112
        radius: Theme.radiusMd
        color: Theme.base
        border.width: 1
        border.color: Theme.surface0

        Column {
            anchors.centerIn: parent
            spacing: Theme.padXs

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: NotificationState.dnd ? "󰂛" : "󰂚"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconLg
                color: NotificationState.dnd ? Theme.mauve : Theme.muted
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: NotificationState.dnd ? "Do Not Disturb is on" : "No notifications"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSm
                color: Theme.muted
            }
        }
    }

    // Scrollable notification history
    Flickable {
        visible: NotificationState.historyCount > 0
        width: parent.width
        height: Math.min(historyCol.implicitHeight, 480)
        contentWidth: width
        contentHeight: historyCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: historyCol
            width: parent.width
            spacing: Theme.padSm

            Repeater {
                model: NotificationState.historyModel

                Rectangle {
                    id: card
                    required property int entryId
                    required property string summary
                    required property string body
                    required property string appName
                    required property string appIcon
                    required property bool critical
                    required property real timestampMs

                    property bool expanded: false

                    width: historyCol.width
                    implicitHeight: cardCol.implicitHeight + Theme.padMd * 2
                    radius: Theme.radiusMd
                    color: cardMouse.containsMouse ? Theme.surface0 : Theme.base
                    border.width: 1
                    border.color: card.critical ? Theme.morphBorderUrgent : Theme.surface0

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    // Left urgency stripe
                    Rectangle {
                        anchors {
                            left: parent.left
                            top: parent.top
                            bottom: parent.bottom
                            leftMargin: 6
                            topMargin: 8
                            bottomMargin: 8
                        }
                        width: 3
                        radius: Theme.radiusPill
                        color: card.critical ? Theme.urgent : Theme.accent
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: (bodyText.truncated || card.expanded) ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (bodyText.truncated || card.expanded)
                                card.expanded = !card.expanded;
                        }
                    }

                    Column {
                        id: cardCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            leftMargin: Theme.padMd + 6
                            rightMargin: Theme.padMd
                            topMargin: Theme.padMd
                        }
                        spacing: 4

                        // App name, timestamp, and dismiss button
                        Item {
                            width: parent.width
                            height: 18

                            Row {
                                anchors.left: parent.left
                                anchors.right: rightMeta.left
                                anchors.rightMargin: Theme.padSm
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Item {
                                    width: 15
                                    height: 15
                                    anchors.verticalCenter: parent.verticalCenter

                                    Image {
                                        id: iconImg
                                        anchors.fill: parent
                                        source: card.appIcon !== "" ? Quickshell.iconPath(card.appIcon, true) : ""
                                        sourceSize.width: 15
                                        sourceSize.height: 15
                                        smooth: true
                                        visible: status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !iconImg.visible
                                        text: card.critical ? "" : "󰂚"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSm
                                        color: card.critical ? Theme.urgent : Theme.accent
                                    }
                                }

                                Text {
                                    width: parent.width - 21
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    text: card.appName
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: Theme.muted
                                }
                            }

                            Row {
                                id: rightMeta
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.formatAge(card.timestampMs, root.nowMs)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: Theme.muted
                                }

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: Theme.radiusPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: closeMouse.containsMouse ? Theme.surface1 : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰅖"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontXs
                                        color: closeMouse.containsMouse ? Theme.text : Theme.muted
                                    }

                                    MouseArea {
                                        id: closeMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NotificationState.removeFromHistory(card.entryId)
                                    }
                                }
                            }
                        }

                        Text {
                            visible: card.summary !== ""
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: card.summary
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontMd
                            font.bold: true
                            color: Theme.text
                        }

                        Text {
                            id: bodyText
                            visible: card.body !== ""
                            width: parent.width
                            wrapMode: Text.WordWrap
                            maximumLineCount: card.expanded ? 99 : 3
                            elide: Text.ElideRight
                            text: card.body
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            color: Theme.subtext
                        }
                    }
                }
            }
        }
    }
}
