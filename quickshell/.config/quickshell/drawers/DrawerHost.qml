import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../state"

PanelWindow {
    id: host

    visible: DrawerState.isOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell-drawer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: DrawerState.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Dimmed backdrop; clicking outside any drawer closes it
    Rectangle {
        anchors.fill: parent
        color: "#5511111b"
        opacity: DrawerState.isOpen ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: DrawerState.close()
        }
    }

    Item {
        id: focusScope
        anchors.fill: parent
        focus: DrawerState.isOpen && !DrawerState.launcherOpen
        Keys.onEscapePressed: DrawerState.close()
    }

    // Bottom drawer: Caelestia-style app launcher
    Launcher {
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 0
        }
    }

    // Top drawer: Caelestia-style dashboard and quick settings
    Dashboard {
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: Theme.barHeight
        }
    }

    // Right drawer: Caelestia-style session / power menu
    SessionMenu {
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right
            rightMargin: 0
        }
    }
}
