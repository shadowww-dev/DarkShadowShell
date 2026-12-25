import QtQuick
import QtQuick.Shapes

// V8.10: a soft inward corner: where a card meets the bar it grows out of, and under the ends of the Flow bar. It is the
// corner between two edges that meet at (0, 0); turn: 0 top left, 1 top right, 2 bottom right, 3 bottom left.
Item {
    id: e
    property color fill: "#141414"
    property real r: 20
    property int turn: 0
    width: r; height: r
    visible: r > 0.5 && !Look.sq
    Shape {
        width: e.r; height: e.r
        rotation: e.turn * 90
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1; strokeColor: "transparent"; fillColor: e.fill
            startX: 0; startY: 0
            PathLine { x: e.r; y: 0 }
            PathArc { x: 0; y: e.r; radiusX: e.r; radiusY: e.r; direction: PathArc.Counterclockwise }
            PathLine { x: 0; y: 0 }
        }
    }
}
