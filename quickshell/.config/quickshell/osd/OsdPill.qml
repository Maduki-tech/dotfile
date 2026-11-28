import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../state"
import "../components"

PanelWindow {
    id: osdWindow

    property string currentIcon: ""
    property real currentRatio: 0
    property string currentLabel: "0%"
    property bool showing: false
    property real morphProgress: showing ? 1 : 0

    Behavior on morphProgress {
        NumberAnimation {
            duration: osdWindow.showing ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    readonly property real targetWidth: 56
    readonly property real targetHeight: 204
    readonly property real currentWidth: targetWidth * morphProgress
    readonly property real currentHeight: targetHeight * (0.5 + 0.5 * morphProgress)

    visible: showing || morphProgress > 0.005
    color: "transparent"

    anchors {
        right: true
    }

    margins {
        right: 0
    }

    implicitWidth: targetWidth
    implicitHeight: targetHeight + Theme.filletRadius * 2
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "quickshell-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function showOsd(icon: string, ratio: real, label: string): void {
        currentIcon = icon;
        currentRatio = Math.max(0, Math.min(1, ratio));
        currentLabel = label;
        showing = true;
        hideTimer.restart();
    }

    Connections {
        target: AudioState
        function onOsdRequested(icon, ratio, label) {
            osdWindow.showOsd(icon, ratio, label);
        }
    }

    Connections {
        target: BrightnessState
        function onOsdRequested(icon, ratio, label) {
            osdWindow.showOsd(icon, ratio, label);
        }
    }

    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: osdWindow.showing = false
    }

    Item {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(1, osdWindow.currentWidth)
        height: osdWindow.currentHeight + Theme.filletRadius * 2

        MorphSurface {
            anchors.fill: parent
            edge: "right"
            bodyWidth: osdWindow.currentWidth
            bodyHeight: osdWindow.currentHeight
            cornerRadius: Theme.radiusMorph
            filletRadius: Theme.filletRadius
            fillColor: Theme.mantle
            borderColor: Theme.morphBorder
        }

        Item {
            x: 0
            y: Theme.filletRadius
            width: osdWindow.currentWidth
            height: osdWindow.currentHeight
            clip: true

            Column {
                anchors {
                    left: parent.left
                    leftMargin: Theme.padSm
                    verticalCenter: parent.verticalCenter
                }
                width: osdWindow.targetWidth - Theme.padSm * 2
                height: osdWindow.targetHeight - Theme.padSm * 2
                spacing: Theme.padSm
                opacity: Math.min(1, osdWindow.morphProgress * 1.45)

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: osdWindow.currentLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: Theme.subtext
                }

                // Vertical level track
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 10
                    height: parent.height - 52
                    radius: Theme.radiusPill
                    color: Theme.surface0

                    Rectangle {
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                        height: Math.max(0, Math.min(parent.height, parent.height * osdWindow.currentRatio))
                        radius: Theme.radiusPill
                        color: Theme.accent

                        Behavior on height {
                            NumberAnimation {
                                duration: Theme.animFast
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: osdWindow.currentIcon
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconMd
                    color: Theme.accent
                }
            }
        }
    }
}
