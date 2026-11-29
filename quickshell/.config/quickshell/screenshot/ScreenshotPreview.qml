import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../state"

PanelWindow {
    id: previewWindow

    property real morphProgress: ScreenshotState.showing ? 1 : 0

    Behavior on morphProgress {
        NumberAnimation {
            duration: ScreenshotState.showing ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    visible: ScreenshotState.showing || morphProgress > 0.005
    color: "transparent"

    anchors {
        bottom: true
        right: true
    }

    margins {
        bottom: 16
        right: 16
    }

    implicitWidth: 312
    implicitHeight: cardCol.implicitHeight + Theme.padMd * 2 + 8
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "quickshell-screenshot-preview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: card
        width: parent.width
        height: cardCol.implicitHeight + Theme.padMd * 2
        y: Math.round((1 - previewWindow.morphProgress) * 28)
        scale: 0.94 + 0.06 * previewWindow.morphProgress
        opacity: Math.min(1, previewWindow.morphProgress * 1.4)
        radius: Theme.radiusLg
        color: Theme.barPillBg
        border.width: 1.5
        border.color: Theme.morphBorder
        clip: true

        HoverHandler {
            onHoveredChanged: ScreenshotState.setHovered(hovered)
        }

        Column {
            id: cardCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Theme.padMd
            }
            spacing: Theme.padSm

            // Header row
            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.padSm

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ScreenshotState.saved ? "󰄬" : "󰄀"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: ScreenshotState.saved ? Theme.green : Theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ScreenshotState.saved ? "Saved to Screenshots" : "Copied to clipboard"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        font.bold: true
                        color: Theme.text
                    }
                }

                Rectangle {
                    id: closeBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: Theme.radiusPill
                    color: closeMouse.containsMouse ? Theme.surface1 : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: closeMouse.containsMouse ? Theme.text : Theme.muted
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ScreenshotState.dismiss()
                    }
                }
            }

            // Thumbnail preview (click to open editor)
            Rectangle {
                id: thumbFrame
                width: parent.width
                height: 156
                radius: Theme.radiusMd
                color: Theme.crust
                border.width: 1
                border.color: thumbMouse.containsMouse ? Theme.accent : Theme.surface0
                clip: true

                Image {
                    id: thumbImg
                    anchors.fill: parent
                    anchors.margins: 4
                    source: ScreenshotState.imagePath !== ""
                        ? ("file://" + ScreenshotState.imagePath)
                        : ""
                    cache: false
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                Rectangle {
                    anchors {
                        right: parent.right
                        bottom: parent.bottom
                        margins: Theme.padSm
                    }
                    width: hintRow.implicitWidth + 14
                    height: 24
                    radius: Theme.radiusPill
                    color: "#dd11111b"
                    border.width: 1
                    border.color: Theme.surface1
                    opacity: thumbMouse.containsMouse ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animFast }
                    }

                    Row {
                        id: hintRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰏫"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.accent
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Open in editor"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.text
                        }
                    }
                }

                MouseArea {
                    id: thumbMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ScreenshotState.openEditor()
                }
            }

            // Action buttons
            Row {
                width: parent.width
                spacing: Theme.padSm

                Rectangle {
                    width: (parent.width - Theme.padSm) / 2
                    height: 32
                    radius: Theme.radiusSm
                    color: editMouse.containsMouse ? Theme.lavender : Theme.accent

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰏫"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSm
                            color: Theme.accentText
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Edit"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            font.bold: true
                            color: Theme.accentText
                        }
                    }

                    MouseArea {
                        id: editMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ScreenshotState.openEditor()
                    }
                }

                Rectangle {
                    width: (parent.width - Theme.padSm) / 2
                    height: 32
                    radius: Theme.radiusSm
                    color: ScreenshotState.saved
                        ? Theme.green
                        : (saveMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ScreenshotState.saved ? "󰄬" : "󰆓"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSm
                            color: ScreenshotState.saved ? Theme.accentText : Theme.text
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ScreenshotState.saved ? "Saved" : "Save"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            font.bold: true
                            color: ScreenshotState.saved ? Theme.accentText : Theme.text
                        }
                    }

                    MouseArea {
                        id: saveMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: ScreenshotState.saved ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: ScreenshotState.saveToDisk()
                    }
                }
            }
        }

        // Bottom accent bar
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: 12
                rightMargin: 12
                bottomMargin: 2
            }
            height: 2
            radius: Theme.radiusPill
            color: ScreenshotState.saved ? Theme.green : Theme.accent
            opacity: ScreenshotState.hovered ? 0.35 : 0.85
        }
    }
}
