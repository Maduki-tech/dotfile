import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../state"

PanelWindow {
    id: notifWindow

    visible: NotificationState.activeModel.count > 0
    color: "transparent"

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 12
        right: 14
    }

    implicitWidth: 340
    implicitHeight: toastCol.implicitHeight + 4
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "quickshell-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Column {
        id: toastCol
        width: parent.width
        spacing: Theme.padSm

        Repeater {
            model: NotificationState.activeModel

            Rectangle {
                id: card
                required property int notifId
                required property string summary
                required property string body
                required property string appName
                required property string appIcon
                required property bool critical
                required property int timeoutMs

                width: toastCol.width
                height: cardCol.implicitHeight + Theme.padMd * 2
                radius: Theme.radiusMd
                color: Theme.base
                border.width: card.critical ? 2 : 1
                border.color: card.critical ? Theme.urgent : Theme.accent

                Timer {
                    running: !card.critical && card.timeoutMs > 0
                    interval: card.timeoutMs > 0 ? card.timeoutMs : 5000
                    onTriggered: NotificationState.dismiss(card.notifId)
                }

                Column {
                    id: cardCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Theme.padMd
                    }
                    spacing: 4

                    Row {
                        width: parent.width
                        spacing: Theme.padSm

                        Item {
                            width: 16
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter

                            Image {
                                id: iconImg
                                anchors.fill: parent
                                source: card.appIcon !== "" ? Quickshell.iconPath(card.appIcon, true) : ""
                                sourceSize.width: 16
                                sourceSize.height: 16
                                smooth: true
                                visible: status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !iconImg.visible
                                text: card.critical ? "" : "󰂚"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSm
                                color: card.critical ? Theme.urgent : Theme.accent
                            }
                        }

                        Text {
                            width: parent.width - 28
                            elide: Text.ElideRight
                            text: card.appName
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.muted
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
                        visible: card.body !== ""
                        width: parent.width
                        wrapMode: Text.WordWrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        text: card.body
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: Theme.subtext
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotificationState.dismiss(card.notifId)
                }

                Rectangle {
                    id: progressBar
                    visible: !card.critical && card.timeoutMs > 0
                    anchors {
                        left: parent.left
                        bottom: parent.bottom
                        leftMargin: 6
                        bottomMargin: 2
                    }
                    height: 2
                    radius: Theme.radiusPill
                    color: Theme.accent
                    width: parent.width - 12

                    NumberAnimation on width {
                        running: progressBar.visible
                        from: card.width - 12
                        to: 0
                        duration: card.timeoutMs > 0 ? card.timeoutMs : 5000
                    }
                }
            }
        }
    }
}
