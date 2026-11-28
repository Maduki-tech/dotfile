import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../theme"

Rectangle {
    id: root

    required property var barWindow

    visible: SystemTray.items.values.length > 0
    implicitWidth: visible ? trayRow.implicitWidth + Theme.padSm * 2 : 0
    height: 28
    radius: Theme.radiusPill
    color: Theme.barPillBg
    border.width: 1
    border.color: Theme.barBorder

    Row {
        id: trayRow
        anchors.centerIn: parent
        spacing: 4

        Repeater {
            model: SystemTray.items

            Rectangle {
                id: trayItem
                required property var modelData

                width: 22
                height: 22
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: trayMouse.containsMouse ? Theme.surface0 : "transparent"

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 16
                    mipmap: true
                    source: {
                        const icon = trayItem.modelData.icon;
                        if (!icon) return "";
                        if (icon.startsWith("/")) return "file://" + icon;
                        if (icon.startsWith("image://icon//")) return "file://" + icon.slice("image://icon/".length);
                        return icon;
                    }
                }

                MouseArea {
                    id: trayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor

                    onClicked: mouse => {
                        const item = trayItem.modelData;
                        const openMenu = (mouse.button === Qt.RightButton) || (mouse.button === Qt.LeftButton && item.onlyMenu);
                        if (openMenu && item.hasMenu) {
                            const pos = trayItem.mapToItem(null, 0, trayItem.height + 4);
                            item.display(root.barWindow, pos.x, pos.y);
                        } else if (mouse.button === Qt.MiddleButton) {
                            item.secondaryActivate();
                        } else if (mouse.button === Qt.LeftButton) {
                            item.activate();
                        }
                    }

                    onWheel: wheel => {
                        trayItem.modelData.scroll(wheel.angleDelta.y, false);
                    }
                }
            }
        }
    }
}
