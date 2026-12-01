import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../state"
import "../components"

PanelWindow {
    id: notifWindow

    // Stay mapped at a fixed size: remapping or resizing a layer surface per animation frame causes lag and flicker.
    visible: !DrawerState.notificationsOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        right: true
    }

    margins {
        top: Theme.barHeight + 4
        right: 0
    }

    implicitWidth: 344
    exclusionMode: ExclusionMode.Ignore
    // Only the toasts take input; the rest of the column is click-through
    mask: Region { item: toastCol }

    WlrLayershell.namespace: "quickshell-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Column {
        id: toastCol
        width: parent.width
        spacing: -6

        Repeater {
            model: NotificationState.activeModel

            Item {
                id: card
                required property int notifId
                required property string summary
                required property string body
                required property string appName
                required property string appIcon
                required property bool critical
                required property int timeoutMs

                property bool closing: false
                property real morphProgress: 0

                Component.onCompleted: morphProgress = 1

                Behavior on morphProgress {
                    NumberAnimation {
                        duration: card.closing ? Theme.animMorphClose : Theme.animMorph
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.morphCurve
                    }
                }

                function startDismiss(): void {
                    if (closing) return;
                    closing = true;
                    morphProgress = 0;
                }

                onMorphProgressChanged: {
                    if (closing && morphProgress <= 0.01)
                        NotificationState.dismissToast(card.notifId);
                }

                readonly property real fillet: 20
                readonly property real targetWidth: toastCol.width
                readonly property real targetHeight: cardCol.implicitHeight + Theme.padMd * 2
                readonly property real currentWidth: targetWidth * morphProgress
                readonly property real currentHeight: targetHeight * (0.65 + 0.35 * morphProgress)

                width: toastCol.width
                height: (currentHeight + fillet * 2) * Math.min(1, morphProgress * 1.8)
                clip: false

                Timer {
                    running: !card.critical && card.timeoutMs > 0 && !card.closing
                    interval: card.timeoutMs > 0 ? card.timeoutMs : 5000
                    onTriggered: card.startDismiss()
                }

                Item {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(1, card.currentWidth)
                    height: card.currentHeight + card.fillet * 2

                    MorphSurface {
                        anchors.fill: parent
                        edge: "right"
                        bodyWidth: card.currentWidth
                        bodyHeight: card.currentHeight
                        cornerRadius: Theme.radiusLg
                        filletRadius: card.fillet
                        fillColor: Theme.barBg
                        borderColor: card.critical ? Theme.morphBorderUrgent : Theme.morphBorder
                    }

                    Item {
                        x: 0
                        y: card.fillet
                        width: card.currentWidth
                        height: card.currentHeight
                        clip: true

                        // Left accent stripe
                        Rectangle {
                            anchors {
                                left: parent.left
                                top: parent.top
                                bottom: parent.bottom
                                leftMargin: 6
                                topMargin: 10
                                bottomMargin: 10
                            }
                            width: 3
                            radius: Theme.radiusPill
                            color: card.critical ? Theme.urgent : Theme.accent
                            opacity: Math.min(1, card.morphProgress * 1.6)
                        }

                        Column {
                            id: cardCol
                            anchors {
                                left: parent.left
                                top: parent.top
                                leftMargin: Theme.padMd + 6
                                topMargin: Theme.padMd
                            }
                            width: card.targetWidth - Theme.padMd * 2 - 6
                            spacing: 4
                            opacity: Math.min(1, card.morphProgress * 1.6)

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
                            onClicked: card.startDismiss()
                        }

                        Rectangle {
                            id: progressBar
                            visible: !card.critical && card.timeoutMs > 0
                            anchors {
                                left: parent.left
                                bottom: parent.bottom
                                leftMargin: 12
                                bottomMargin: 2
                            }
                            height: 2
                            radius: Theme.radiusPill
                            color: Theme.accent
                            width: card.targetWidth - 18

                            NumberAnimation on width {
                                running: progressBar.visible
                                from: card.targetWidth - 18
                                to: 0
                                duration: card.timeoutMs > 0 ? card.timeoutMs : 5000
                            }
                        }
                    }
                }
            }
        }
    }
}
