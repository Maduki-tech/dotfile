import QtQuick
import Quickshell.Hyprland
import "../theme"

Rectangle {
    id: root

    required property var hyprMonitor
    property int workspacesPerMonitor: 5
    property int monitorStride: 10

    readonly property int monitorBase: (root.hyprMonitor && root.hyprMonitor.id >= 0)
        ? root.hyprMonitor.id * root.monitorStride
        : 0

    function workspaceForId(id) {
        const list = Hyprland.workspaces.values || [];
        for (let i = 0; i < list.length; i++) {
            const ws = list[i];
            if (ws && ws.id === id)
                return ws;
        }
        return null;
    }

    function focusWorkspace(id) {
        if (Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })");
        else
            Hyprland.dispatch("workspace " + id);
    }

    function cycleWorkspace(delta) {
        const activeWs = root.hyprMonitor ? root.hyprMonitor.activeWorkspace : null;
        let curSlot = 1;
        if (activeWs && activeWs.id > root.monitorBase && activeWs.id <= root.monitorBase + root.workspacesPerMonitor)
            curSlot = activeWs.id - root.monitorBase;
        const nextSlot = (((curSlot - 1 + delta) % root.workspacesPerMonitor) + root.workspacesPerMonitor) % root.workspacesPerMonitor + 1;
        root.focusWorkspace(root.monitorBase + nextSlot);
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
            model: root.workspacesPerMonitor

            Item {
                id: wsItem
                required property int index

                readonly property int slot: index + 1
                readonly property int wsId: root.monitorBase + slot
                readonly property var ws: root.workspaceForId(wsId)
                readonly property bool isOccupied: ws !== null && ws.toplevels.values.length > 0
                readonly property bool isActive: (root.hyprMonitor
                    && root.hyprMonitor.activeWorkspace
                    && root.hyprMonitor.activeWorkspace.id === wsId)
                    || (ws !== null && ws.active)
                readonly property bool isUrgent: ws !== null && ws.urgent

                width: isActive ? 28 : 14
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
                        text: String(slot)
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
                    onClicked: root.focusWorkspace(wsId)
                }
            }
        }
    }
}
