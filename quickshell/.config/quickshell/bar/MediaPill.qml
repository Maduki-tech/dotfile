import QtQuick
import Quickshell
import "../theme"
import "../state"

Rectangle {
    id: root

    visible: MediaState.hasPlayer
    implicitWidth: visible ? Math.min(240, row.implicitWidth + Theme.padMd * 2) : 0
    height: 28
    radius: Theme.radiusPill
    color: DrawerState.mediaOpen
        ? Theme.surface1
        : (pillMouse.containsMouse ? Theme.barPillHover : Theme.barPillBg)
    border.width: 1
    border.color: DrawerState.mediaOpen ? Theme.accent : Theme.barBorder

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    Row {
        id: row
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: Theme.padMd
            rightMargin: Theme.padMd
        }
        spacing: 6

        Text {
            id: stateIcon
            anchors.verticalCenter: parent.verticalCenter
            text: MediaState.playing ? "󰎈" : "󰏤"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontMd
            color: MediaState.playing ? Theme.accent : Theme.muted
        }

        Text {
            width: Math.min(implicitWidth, 196)
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: MediaState.artist !== ""
                ? (MediaState.artist + " - " + MediaState.title)
                : MediaState.title
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSm
            color: MediaState.playing ? Theme.text : Theme.subtext
        }
    }

    MouseArea {
        id: pillMouse
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton)
                MediaState.togglePlaying();
            else
                DrawerState.toggle("media");
        }
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0)
                MediaState.previous();
            else if (wheel.angleDelta.y < 0)
                MediaState.next();
        }
    }
}
