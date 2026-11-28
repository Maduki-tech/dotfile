import QtQuick
import Quickshell
import "../theme"

Rectangle {
    id: root

    property bool showDate: false

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    width: 32
    height: clockCol.implicitHeight + Theme.padSm * 2
    radius: Theme.radiusMd
    color: clockMouse.containsMouse ? Theme.surface0 : "transparent"

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    Column {
        id: clockCol
        anchors.centerIn: parent
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, root.showDate ? "dd" : "HH")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontLg
            font.bold: true
            color: Theme.text
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, root.showDate ? "MM" : "mm")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontLg
            font.bold: true
            color: root.showDate ? Theme.accent : Theme.subtext
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.showDate
                ? Qt.formatDateTime(clock.date, "yy")
                : Qt.formatDateTime(clock.date, "ddd").toUpperCase()
            font.family: Theme.fontFamily
            font.pixelSize: 9
            color: Theme.muted
        }
    }

    MouseArea {
        id: clockMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.showDate = !root.showDate
    }
}
