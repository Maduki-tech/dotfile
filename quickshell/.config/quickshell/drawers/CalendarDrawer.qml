import QtQuick
import Quickshell
import "../theme"
import "../state"
import "../components"

Item {
    id: root

    readonly property bool isOpen: DrawerState.calendarOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    SystemClock {
        id: dayClock
        precision: SystemClock.Hours
    }

    function shiftMonth(delta: int): void {
        const d = new Date(grid.year, grid.month + delta, 1);
        grid.year = d.getFullYear();
        grid.month = d.getMonth();
    }

    function resetToToday(): void {
        grid.year = dayClock.date.getFullYear();
        grid.month = dayClock.date.getMonth();
    }

    // Every open starts on the current month
    onIsOpenChanged: if (isOpen) resetToToday()

    readonly property real targetWidth: 300
    readonly property real targetHeight: content.implicitHeight + Theme.padLg * 2
    readonly property real currentWidth: targetWidth * (0.52 + 0.48 * morphProgress)
    readonly property real currentHeight: targetHeight * morphProgress

    visible: animatingOrOpen
    width: targetWidth + Theme.filletRadius * 2
    height: Math.max(1, currentHeight)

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
        fillColor: Theme.barBg
        borderColor: Theme.morphBorder
    }

    FocusScope {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: root.currentWidth
        height: root.currentHeight
        clip: true
        focus: root.isOpen

        Keys.onEscapePressed: DrawerState.close()
        Keys.onLeftPressed: root.shiftMonth(-1)
        Keys.onRightPressed: root.shiftMonth(1)

        // Absorb clicks inside the drawer so the backdrop does not close it
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: content
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Theme.padLg
            }
            width: root.targetWidth - Theme.padLg * 2
            spacing: Theme.padMd
            opacity: Math.min(1, root.morphProgress * 1.45)

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Qt.formatDateTime(dayClock.date, "dddd, d MMMM yyyy")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLg
                font.bold: true
                color: Theme.text
            }

            Item {
                width: parent.width
                height: 28

                Repeater {
                    model: [{ icon: "󰅁", delta: -1 }, { icon: "󰅂", delta: 1 }]

                    Rectangle {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        x: modelData.delta < 0 ? 0 : parent.width - width
                        width: 28
                        height: 28
                        radius: Theme.radiusPill
                        color: navMouse.containsMouse ? Theme.surface0 : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconMd
                            color: Theme.text
                        }

                        MouseArea {
                            id: navMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.shiftMonth(modelData.delta)
                        }
                    }
                }

                // Month label; click jumps back to the current month
                Text {
                    anchors.centerIn: parent
                    text: Qt.formatDate(new Date(grid.year, grid.month, 1), "MMMM yyyy")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontMd
                    font.bold: true
                    color: grid.showingToday ? Theme.text : Theme.accent

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: grid.showingToday ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: root.resetToToday()
                    }
                }
            }

            CalendarGrid {
                id: grid
                width: parent.width
                today: dayClock.date
            }
        }
    }
}
