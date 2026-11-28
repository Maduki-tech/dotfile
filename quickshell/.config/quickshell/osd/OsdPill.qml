import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../state"

PanelWindow {
    id: osdWindow

    property string currentIcon: ""
    property real currentRatio: 0
    property string currentLabel: "0%"
    property bool showing: false

    visible: showing
    color: "transparent"

    anchors {
        right: true
    }

    margins {
        right: 16
    }

    implicitWidth: 52
    implicitHeight: 200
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

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusPill
        color: Theme.base
        border.width: 1
        border.color: Theme.surface1

        Column {
            anchors {
                fill: parent
                margins: Theme.padSm
            }
            spacing: Theme.padSm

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
