import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../theme"

PanelWindow {
    id: borderWindow

    required property var modelData
    screen: modelData

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    // 100% click-through so windows and desktop receive all pointer input
    mask: Region {}

    WlrLayershell.namespace: "quickshell-border"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Shape {
        id: frameShape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        readonly property real topY: Theme.barHeight
        readonly property real t: Theme.frameThickness
        readonly property real r: Theme.frameInnerRadius
        readonly property real w: width
        readonly property real h: height

        // Outer frame with rounded inner viewport cutout
        ShapePath {
            fillColor: Theme.barBg
            strokeColor: "transparent"
            strokeWidth: 0
            fillRule: ShapePath.OddEvenFill

            // Outer rectangle starting right below the top bar
            startX: 0
            startY: frameShape.topY
            PathLine { x: frameShape.w; y: frameShape.topY }
            PathLine { x: frameShape.w; y: frameShape.h }
            PathLine { x: 0; y: frameShape.h }
            PathLine { x: 0; y: frameShape.topY }

            // Inner rounded rectangle cutout
            PathMove { x: frameShape.t + frameShape.r; y: frameShape.topY }
            PathLine { x: frameShape.w - frameShape.t - frameShape.r; y: frameShape.topY }
            PathArc {
                x: frameShape.w - frameShape.t
                y: frameShape.topY + frameShape.r
                radiusX: frameShape.r
                radiusY: frameShape.r
                direction: PathArc.Clockwise
            }
            PathLine { x: frameShape.w - frameShape.t; y: frameShape.h - frameShape.t - frameShape.r }
            PathArc {
                x: frameShape.w - frameShape.t - frameShape.r
                y: frameShape.h - frameShape.t
                radiusX: frameShape.r
                radiusY: frameShape.r
                direction: PathArc.Clockwise
            }
            PathLine { x: frameShape.t + frameShape.r; y: frameShape.h - frameShape.t }
            PathArc {
                x: frameShape.t
                y: frameShape.h - frameShape.t - frameShape.r
                radiusX: frameShape.r
                radiusY: frameShape.r
                direction: PathArc.Clockwise
            }
            PathLine { x: frameShape.t; y: frameShape.topY + frameShape.r }
            PathArc {
                x: frameShape.t + frameShape.r
                y: frameShape.topY
                radiusX: frameShape.r
                radiusY: frameShape.r
                direction: PathArc.Clockwise
            }
        }

        // Subtle inner hairline along the rounded viewport edge
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.barBorder
            strokeWidth: 1

            startX: frameShape.t + frameShape.r
            startY: frameShape.topY + 0.5
            PathLine { x: frameShape.w - frameShape.t - frameShape.r; y: frameShape.topY + 0.5 }
            PathArc {
                x: frameShape.w - frameShape.t - 0.5
                y: frameShape.topY + frameShape.r
                radiusX: frameShape.r - 0.5
                radiusY: frameShape.r - 0.5
                direction: PathArc.Clockwise
            }
            PathLine { x: frameShape.w - frameShape.t - 0.5; y: frameShape.h - frameShape.t - frameShape.r }
            PathArc {
                x: frameShape.w - frameShape.t - frameShape.r
                y: frameShape.h - frameShape.t - 0.5
                radiusX: frameShape.r - 0.5
                radiusY: frameShape.r - 0.5
                direction: PathArc.Clockwise
            }
            PathLine { x: frameShape.t + frameShape.r; y: frameShape.h - frameShape.t - 0.5 }
            PathArc {
                x: frameShape.t + 0.5
                y: frameShape.h - frameShape.t - frameShape.r
                radiusX: frameShape.r - 0.5
                radiusY: frameShape.r - 0.5
                direction: PathArc.Clockwise
            }
            PathLine { x: frameShape.t + 0.5; y: frameShape.topY + frameShape.r }
            PathArc {
                x: frameShape.t + frameShape.r
                y: frameShape.topY + 0.5
                radiusX: frameShape.r - 0.5
                radiusY: frameShape.r - 0.5
                direction: PathArc.Clockwise
            }
        }
    }
}
