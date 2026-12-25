import QtQuick

// V8.30: the shapes on the big cards (Home, Update Center, About): a wheel, a rounded square and your own shape that roll to and
// fro along the floor of the card. They really roll: as far round as they go along, and the square goes up and down over its
// corners. A click on the card gives them a push. Nothing runs while the page is not on the screen.
Item {
    id: rs
    property color color: M3.primary
    property bool running: visible
    property real strong: 1                    // how clearly they show
    property real from: 0.42                   // where they may go: a part of the width
    property real to: 1.02
    property real big: 1
    anchors.fill: parent
    clip: true
    property real t: 40
    property real push: 0
    NumberAnimation { id: pushA; target: rs; property: "push"; from: 1; to: 0; duration: 2600; easing.type: Easing.OutCubic }
    function kick() { pushA.restart() }
    FrameAnimation { running: rs.running && rs.visible && Prefs.shown && !M3.sq; onTriggered: rs.t += Math.min(0.05, frameTime) * (1 + 7 * rs.push) }
    TapHandler { onTapped: rs.kick() }

    component Roller: Item {
        id: ro
        property real r: 60
        property real slow: 30                 // seconds to and fro
        property real phase: 0
        property real sink: 0.2                // how far it stands in the floor
        property string kind: "wheel"
        property real a: 0.12
        readonly property real lo: rs.width * rs.from + r
        readonly property real hi: Math.max(lo + 1, rs.width * rs.to - r)
        readonly property real cx: (lo + hi) / 2 + (hi - lo) / 2 * Math.sin((rs.t / slow + phase) * Math.PI * 2)
        readonly property real turn: cx / r     // radians
        // the square: its middle is as high as the corner it stands on
        readonly property real corner: 0.42 * r
        readonly property real side: 0.86 * r
        readonly property real high: kind === "square" ? (side - corner) * (Math.abs(Math.cos(turn)) + Math.abs(Math.sin(turn))) + corner : r
        x: cx - r; y: rs.height + sink * r - high - r
        width: 2 * r; height: 2 * r
        rotation: turn * 57.2958
        opacity: a * rs.strong
        Rectangle { visible: ro.kind === "wheel"; anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: ro.r * 0.42; border.color: rs.color }
        Rectangle { visible: ro.kind === "wheel"; x: ro.r * 0.86; y: ro.r * 0.6; width: ro.r * 0.28; height: width; radius: width / 2; color: rs.color }
        Rectangle { visible: ro.kind === "square"; anchors.centerIn: parent; width: ro.side * 2; height: width; radius: ro.corner; color: rs.color; antialiasing: true }
        Blob { visible: ro.kind === "shape"; anchors.fill: parent; kind: Prefs.accentShape; color: rs.color }
    }
    Roller { kind: "wheel"; r: rs.height * 0.46 * rs.big; slow: 47; phase: 0.18; sink: 0.5; a: 0.13 }
    Roller { kind: "square"; r: rs.height * 0.3 * rs.big; slow: 34; phase: 0.62; sink: 0.12; a: 0.15 }
    Roller { kind: "shape"; r: rs.height * 0.17 * rs.big; slow: 23; phase: 0.36; sink: 0; a: 0.2 }
}
