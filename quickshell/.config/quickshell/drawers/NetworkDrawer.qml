import QtQuick
import Quickshell
import "../theme"
import "../state"
import "../components"
import "panels"

Item {
    id: root

    readonly property bool isOpen: DrawerState.networkOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    readonly property real targetWidth: 388
    readonly property real targetHeight: panel.implicitHeight + Theme.padLg * 2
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
        id: drawerScope
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: root.currentWidth
        height: root.currentHeight
        clip: true
        focus: root.isOpen

        Keys.onEscapePressed: {
            if (panel.hasActivePrompt)
                panel.closePasswordPrompt();
            else
                DrawerState.close();
        }

        // Absorb clicks inside the drawer so the backdrop does not close it
        MouseArea {
            anchors.fill: parent
        }

        NetworkPanel {
            id: panel
            active: root.isOpen
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Theme.padLg
            }
            width: root.targetWidth - Theme.padLg * 2
            opacity: Math.min(1, root.morphProgress * 1.45)

            onFocusRequested: drawerScope.forceActiveFocus()
        }
    }
}
