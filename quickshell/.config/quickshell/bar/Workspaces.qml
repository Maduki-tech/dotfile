import QtQuick
import Quickshell.Hyprland
import "../theme"

Rectangle {
    id: root

    required property var hyprMonitor
    property int minWorkspaces: 5

    readonly property int maxWorkspaceId: {
        let maxId = minWorkspaces;
        const list = Hyprland.workspaces.values || [];
        for (let i = 0; i < list.length; i++) {
            const ws = list[i];
            if (!ws || ws.id <= 0)
                continue;
            if (!root.hyprMonitor || !ws.monitor || ws.monitor === root.hyprMonitor) {
                if (ws.id > maxId)
                    maxId = ws.id;
            }
        }
        return maxId;
    }

    function workspaceForId(id) {
        const list = Hyprland.workspaces.values || [];
        for (let i = 0; i < list.length; i++) {
            const ws = list[i];
            if (ws && ws.id === id)
                return ws;
        }
        return null;
    }

    function cycleWorkspace(delta) {
        const activeWs = root.hyprMonitor ? root.hyprMonitor.activeWorkspace : null;
        const curId = (activeWs && activeWs.id > 0) ? activeWs.id : 1;
        const maxId = root.maxWorkspaceId;
        const nextId = (((curId - 1 + delta) % maxId) + maxId) % maxId + 1;
        Hyprland.dispatch("workspace " + nextId);
    }

    implicitWidth: wsRow.implicitWidth + Theme.padSm * 2
    height: 28
    radius: Theme.radiusPill
    color: Theme.barPillBg
    border.width: 1
    border.color: Theme.barBorder

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0)
                root.cycleWorkspace(-1);
            else if (wheel.angleDelta.y < 0)
                root.cycleWorkspace(1);
        }
    }

    Row {
        id: wsRow
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: root.maxWorkspaceId

            Item {
                id: wsItem
                required property int index

                readonly property int wsId: index + 1
                readonly property var ws: root.workspaceForId(wsId)
                readonly property bool belongsHere: ws !== null
                    && (!root.hyprMonitor || !ws.monitor || ws.monitor === root.hyprMonitor)
                readonly property bool isOccupied: belongsHere && ws.toplevels.values.length > 0
                readonly property bool isActive: belongsHere && ws.active
                readonly property bool isUrgent: belongsHere && ws.urgent

                visible: wsId <= root.minWorkspaces || belongsHere
                width: visible ? (isActive ? 28 : 14) : 0
                height: 20
                anchors.verticalCenter: parent.verticalCenter

                Behavior on width {
                    NumberAnimation {
                        duration: Theme.animNormal
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: isActive ? 26 : (wsMouse.containsMouse ? 12 : 8)
                    height: isActive ? 16 : (wsMouse.containsMouse ? 12 : 8)
                    radius: Theme.radiusPill
                    color: isUrgent
                        ? Theme.urgent
                        : (isActive
                            ? Theme.accent
                            : (wsMouse.containsMouse
                                ? (isOccupied ? Theme.text : Theme.subtext)
                                : (isOccupied ? Theme.lavender : Theme.surface1)))

                    Behavior on width {
                        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                    }
                    Behavior on height {
                        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: isActive
                        text: ws ? ws.name : String(wsId)
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        font.bold: true
                        color: Theme.accentText
                    }
                }

                MouseArea {
                    id: wsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (ws)
                            ws.activate();
                        else
                            Hyprland.dispatch("workspace " + wsId);
                    }
                }
            }
        }
    }
}
