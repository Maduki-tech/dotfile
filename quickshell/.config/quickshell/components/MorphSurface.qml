import QtQuick
import QtQuick.Shapes
import "../theme"

Item {
    id: root

    // "top" (morphs out of top bar), "bottom" (morphs out of bottom frame), or "right" (morphs out of right edge)
    property string edge: "top"
    property real bodyWidth: 0
    property real bodyHeight: 0
    property real cornerRadius: Theme.radiusMorph
    property real filletRadius: Theme.filletRadius
    property color fillColor: Theme.barBg
    property color borderColor: Theme.morphBorder
    property real borderWidth: 1.5

    readonly property real bw: Math.max(0, bodyWidth)
    readonly property real bh: Math.max(0, bodyHeight)
    readonly property real fMax: Math.max(0, filletRadius)

    implicitWidth: (edge === "top" || edge === "bottom") ? (bw + fMax * 2) : bw
    implicitHeight: (edge === "top" || edge === "bottom") ? bh : (bh + fMax * 2)

    Shape {
        id: topShape
        visible: root.edge === "top" && root.bw > 0.5 && root.bh > 0.5
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        readonly property real f: Math.max(0, Math.min(root.fMax, root.bh / 2))
        readonly property real r: Math.max(0, Math.min(root.cornerRadius, root.bw / 2, root.bh / 2))

        ShapePath {
            fillColor: root.fillColor
            strokeColor: "transparent"
            strokeWidth: 0

            startX: root.fMax - topShape.f
            startY: 0

            PathArc {
                x: root.fMax
                y: topShape.f
                radiusX: topShape.f
                radiusY: topShape.f
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.fMax
                y: root.bh - topShape.r
            }
            PathArc {
                x: root.fMax + topShape.r
                y: root.bh
                radiusX: topShape.r
                radiusY: topShape.r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.fMax + root.bw - topShape.r
                y: root.bh
            }
            PathArc {
                x: root.fMax + root.bw
                y: root.bh - topShape.r
                radiusX: topShape.r
                radiusY: topShape.r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.fMax + root.bw
                y: topShape.f
            }
            PathArc {
                x: root.fMax + root.bw + topShape.f
                y: 0
                radiusX: topShape.f
                radiusY: topShape.f
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.fMax - topShape.f
                y: 0
            }
        }

        // Open contour highlight along the morphed outer silhouette only
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            strokeWidth: root.borderWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            startX: root.fMax - topShape.f
            startY: 0.5

            PathArc {
                x: root.fMax
                y: topShape.f
                radiusX: topShape.f
                radiusY: topShape.f
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.fMax
                y: root.bh - topShape.r
            }
            PathArc {
                x: root.fMax + topShape.r
                y: root.bh - 0.5
                radiusX: topShape.r
                radiusY: topShape.r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.fMax + root.bw - topShape.r
                y: root.bh - 0.5
            }
            PathArc {
                x: root.fMax + root.bw
                y: root.bh - topShape.r
                radiusX: topShape.r
                radiusY: topShape.r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.fMax + root.bw
                y: topShape.f
            }
            PathArc {
                x: root.fMax + root.bw + topShape.f
                y: 0.5
                radiusX: topShape.f
                radiusY: topShape.f
                direction: PathArc.Clockwise
            }
        }
    }

    Shape {
        id: rightShape
        visible: root.edge === "right" && root.bw > 0.5 && root.bh > 0.5
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        readonly property real f: Math.max(0, Math.min(root.fMax, root.bw / 2))
        readonly property real r: Math.max(0, Math.min(root.cornerRadius, root.bw / 2, root.bh / 2))

        ShapePath {
            fillColor: root.fillColor
            strokeColor: "transparent"
            strokeWidth: 0

            startX: root.bw
            startY: root.fMax - rightShape.f

            PathArc {
                x: root.bw - rightShape.f
                y: root.fMax
                radiusX: rightShape.f
                radiusY: rightShape.f
                direction: PathArc.Clockwise
            }
            PathLine {
                x: rightShape.r
                y: root.fMax
            }
            PathArc {
                x: 0
                y: root.fMax + rightShape.r
                radiusX: rightShape.r
                radiusY: rightShape.r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: 0
                y: root.fMax + root.bh - rightShape.r
            }
            PathArc {
                x: rightShape.r
                y: root.fMax + root.bh
                radiusX: rightShape.r
                radiusY: rightShape.r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.bw - rightShape.f
                y: root.fMax + root.bh
            }
            PathArc {
                x: root.bw
                y: root.fMax + root.bh + rightShape.f
                radiusX: rightShape.f
                radiusY: rightShape.f
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.bw
                y: root.fMax - rightShape.f
            }
        }

        // Open contour highlight along the morphed outer silhouette only
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            strokeWidth: root.borderWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            startX: root.bw - 0.5
            startY: root.fMax - rightShape.f

            PathArc {
                x: root.bw - rightShape.f
                y: root.fMax
                radiusX: rightShape.f
                radiusY: rightShape.f
                direction: PathArc.Clockwise
            }
            PathLine {
                x: rightShape.r
                y: root.fMax
            }
            PathArc {
                x: 0.5
                y: root.fMax + rightShape.r
                radiusX: rightShape.r
                radiusY: rightShape.r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: 0.5
                y: root.fMax + root.bh - rightShape.r
            }
            PathArc {
                x: rightShape.r
                y: root.fMax + root.bh
                radiusX: rightShape.r
                radiusY: rightShape.r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.bw - rightShape.f
                y: root.fMax + root.bh
            }
            PathArc {
                x: root.bw - 0.5
                y: root.fMax + root.bh + rightShape.f
                radiusX: rightShape.f
                radiusY: rightShape.f
                direction: PathArc.Clockwise
            }
        }
    }

    Shape {
        id: bottomShape
        visible: root.edge === "bottom" && root.bw > 0.5 && root.bh > 0.5
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        readonly property real f: Math.max(0, Math.min(root.fMax, root.bh / 2))
        readonly property real r: Math.max(0, Math.min(root.cornerRadius, root.bw / 2, root.bh / 2))

        ShapePath {
            fillColor: root.fillColor
            strokeColor: "transparent"
            strokeWidth: 0

            startX: root.fMax - bottomShape.f
            startY: root.bh

            PathArc {
                x: root.fMax
                y: root.bh - bottomShape.f
                radiusX: bottomShape.f
                radiusY: bottomShape.f
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.fMax
                y: bottomShape.r
            }
            PathArc {
                x: root.fMax + bottomShape.r
                y: 0
                radiusX: bottomShape.r
                radiusY: bottomShape.r
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.fMax + root.bw - bottomShape.r
                y: 0
            }
            PathArc {
                x: root.fMax + root.bw
                y: bottomShape.r
                radiusX: bottomShape.r
                radiusY: bottomShape.r
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.fMax + root.bw
                y: root.bh - bottomShape.f
            }
            PathArc {
                x: root.fMax + root.bw + bottomShape.f
                y: root.bh
                radiusX: bottomShape.f
                radiusY: bottomShape.f
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.fMax - bottomShape.f
                y: root.bh
            }
        }

        // Open contour highlight along the morphed outer silhouette only
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            strokeWidth: root.borderWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            startX: root.fMax - bottomShape.f
            startY: root.bh - 0.5

            PathArc {
                x: root.fMax
                y: root.bh - bottomShape.f
                radiusX: bottomShape.f
                radiusY: bottomShape.f
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.fMax
                y: bottomShape.r
            }
            PathArc {
                x: root.fMax + bottomShape.r
                y: 0.5
                radiusX: bottomShape.r
                radiusY: bottomShape.r
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.fMax + root.bw - bottomShape.r
                y: 0.5
            }
            PathArc {
                x: root.fMax + root.bw
                y: bottomShape.r
                radiusX: bottomShape.r
                radiusY: bottomShape.r
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.fMax + root.bw
                y: root.bh - bottomShape.f
            }
            PathArc {
                x: root.fMax + root.bw + bottomShape.f
                y: root.bh - 0.5
                radiusX: bottomShape.f
                radiusY: bottomShape.f
                direction: PathArc.Counterclockwise
            }
        }
    }
}
