import QtQuick
import QtQuick.Shapes

// Where you are in the tour, the way our logo moves: an orbit with a dot for every step, and an electron that runs along
// it to the step you are on. The part behind it is lit. A click on a dot goes there.
Item {
    id: o
    property int count: 7
    property int at: 0
    signal go(int i)
    height: 58
    readonly property real rx: width / 2 - 12
    readonly property real ry: 20
    // the lower half of the orbit, from left to right
    function px(k) { return width / 2 - rx * Math.cos(Math.PI * k) }
    function py(k) { return 14 + ry * Math.sin(Math.PI * k) }
    property real k: count > 1 ? at / (count - 1) : 0
    Behavior on k { NumberAnimation { duration: 760; easing.type: Easing.InOutCubic } }
    Shape {
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.09); strokeWidth: 1.5; fillColor: "transparent"; PathAngleArc { centerX: o.width / 2; centerY: 14; radiusX: o.rx; radiusY: o.ry; startAngle: 180; sweepAngle: 180 } }
        ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.17); strokeWidth: 2; fillColor: "transparent"; PathAngleArc { centerX: o.width / 2; centerY: 14; radiusX: o.rx; radiusY: o.ry; startAngle: 0; sweepAngle: 180 } }
        ShapePath { strokeColor: W.key; strokeWidth: 2.5; capStyle: ShapePath.RoundCap; fillColor: "transparent"; PathAngleArc { centerX: o.width / 2; centerY: 14; radiusX: o.rx; radiusY: o.ry; startAngle: 180; sweepAngle: -180 * Math.max(0.001, o.k) } }
    }
    Repeater {
        model: o.count
        Rectangle {
            id: dot
            required property int index
            readonly property real p: o.count > 1 ? index / (o.count - 1) : 0
            readonly property bool past: o.k >= p - 0.01
            width: 9; height: 9; radius: 5; x: o.px(p) - width / 2; y: o.py(p) - height / 2
            color: past ? W.key : Qt.hsla(W.hue, W.sat * 0.2, 0.34, 1)
            Behavior on color { ColorAnimation { duration: 260 } }
            scale: dm.containsMouse ? 1.5 : 1
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            MouseArea { id: dm; anchors.fill: parent; anchors.margins: -10; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: o.go(dot.index) }
        }
    }
    // the electron, its glow and its tail
    Repeater {
        model: 5
        Rectangle {
            required property int index
            readonly property real q: Math.max(0, Math.min(1, o.k - index * 0.012))
            width: 17 - index * 2.6; height: width; radius: width / 2; x: o.px(q) - width / 2; y: o.py(q) - height / 2; z: 5 - index
            color: index === 0 ? "#ffffff" : W.key; opacity: index === 0 ? 1 : 0.5 - index * 0.09
        }
    }
    Rectangle { width: 40; height: 40; radius: 20; x: o.px(o.k) - 20; y: o.py(o.k) - 20; color: W.key; opacity: 0.16
        SequentialAnimation on scale { running: o.visible; loops: Animation.Infinite; NumberAnimation { to: 1.18; duration: 1100; easing.type: Easing.InOutSine } NumberAnimation { to: 0.9; duration: 1100; easing.type: Easing.InOutSine } } }
}
