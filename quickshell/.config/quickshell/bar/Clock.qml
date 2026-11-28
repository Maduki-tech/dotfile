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

    implicitWidth: clockText.implicitWidth + Theme.padMd * 2
    height: 28
    radius: Theme.radiusPill
    color: clockMouse.containsMouse ? Theme.surface0 : Theme.base
    border.width: 1
    border.color: Theme.surface0

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    Text {
        id: clockText
        anchors.centerIn: parent
        text: Qt.formatDateTime(clock.date, root.showDate ? "yyyy-MM-dd HH:mm" : "ddd HH:mm")
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontMd
        font.bold: true
        color: Theme.text
    }

    MouseArea {
        id: clockMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.showDate = !root.showDate
    }
}
