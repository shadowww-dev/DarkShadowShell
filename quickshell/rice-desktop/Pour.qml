import Quickshell
import Quickshell.Wayland
import QtQuick

// V9.1.2: a window that is one big card and comes out of the bar. With the Flow bar it is one piece with it and pours out of its
// middle; over a game (or with another bar) it drops in from the edge of the screen. The window is as big as the card, so a
// frame of its way in costs the card and not the whole screen. What it shows goes inside; `t` runs evenly from 0 to 1.
PanelWindow {
    id: pw
    property var bar: null
    property var pal: null
    property bool open: false
    property real cardW: 880
    property real cardH: 400
    property color fill: pal ? pal.surface : "#141414"
    default property alias inside: hold.data
    readonly property alias card: shape
    property real t: 0
    property bool hug: false
    property bool up: false
    property bool pre: false                    // the clear sheet behind it (Catch.qml) comes first, so it lies below
    function show() {
        if (pre) return
        hug = !!bar && bar.flow && bar.on && !bar.vertical && !(ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen)
        up = hug ? bar.atBottom : false
        pre = true
        Qt.callLater(function() { if (pw.pre) { pw.open = true; goT.restart() } })
    }
    function hide() { pre = false; if (!open) return; open = false; goT.stop(); run(0, 230) }
    NumberAnimation { id: tA; target: pw; property: "t"; easing.type: Easing.Linear }
    Timer { id: goT; interval: 30; onTriggered: pw.run(1, 480) }
    function run(v, ms) { tA.stop(); tA.from = t; tA.to = v; tA.duration = Math.max(1, ms * Math.abs(v - t)); tA.start(); Look.hush(ms + 80) }
    function back(x, s) { const p = Math.max(0, Math.min(1, x)) - 1; return 1 + (s + 1) * p * p * p + s * p * p }
    readonly property real kh: open ? back(t / 0.85, hug ? 0.7 : 0.4) : t * t
    readonly property real kw: open ? back((t - 0.08) / 0.92, 0.45) : Math.pow(t, 1.4)

    // where it lies on the screen
    readonly property rect spot: { const w = screen ? screen.width : 1920, h = screen ? screen.height : 1080; return Qt.rect((w - cardW) / 2, up ? h - edge - off - cardH : edge + off, cardW, cardH) }
    screen: Mon.screen
    visible: open || (t > 0.005 && !closeT.done)
    Timer { id: closeT; property bool done: false; interval: 600; running: !pw.open; onRunningChanged: if (running) done = false; onTriggered: done = true }
    color: "transparent"
    anchors { top: !pw.up; bottom: pw.up }
    readonly property int off: hug ? 0 : 12
    readonly property real edge: hug && bar.shownBar ? bar.barH + bar.gap * 2 : 0
    margins { top: pw.edge; bottom: pw.edge }
    implicitWidth: cardW + 52
    implicitHeight: cardH + off + 34
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    MouseArea { anchors.fill: parent; onClicked: pw.hide() }
    Item { focus: pw.open; Keys.onEscapePressed: pw.hide() }

    Item {
        id: shape
        width: Math.max(20, 96 + (pw.cardW - 96) * pw.kw)
        height: Math.max(0, pw.cardH * pw.kh)
        x: (pw.width - width) / 2
        y: pw.up ? pw.height - height - pw.off : pw.off - (pw.hug ? 0 : (1 - Math.min(1, pw.kh)) * 30)
        opacity: pw.hug ? 1 : Math.min(1, pw.t * 5)
        Rectangle {
            anchors.fill: parent
            readonly property real r: Look.sq ? 0 : Math.min(height / 2, width / 2, 32)
            topLeftRadius: pw.hug && !pw.up ? 0 : r; topRightRadius: topLeftRadius
            bottomLeftRadius: pw.hug && pw.up ? 0 : r; bottomRightRadius: bottomLeftRadius
            color: pw.hug ? pw.bar.flowFill : pw.fill
            border.width: pw.hug ? 0 : 1; border.color: pw.pal ? pw.pal.line : Qt.rgba(1, 1, 1, 0.06)
            Frame { }
        }
        readonly property real er: pw.hug && !Look.sq ? Math.min(22, height * 0.5) : 0
        Ear { r: shape.er; fill: pw.hug ? pw.bar.flowFill : "transparent"; turn: pw.up ? 2 : 1; x: -r; y: pw.up ? shape.height - r : 0 }
        Ear { r: shape.er; fill: pw.hug ? pw.bar.flowFill : "transparent"; turn: pw.up ? 3 : 0; x: shape.width; y: pw.up ? shape.height - r : 0 }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Item {
            anchors.fill: parent; clip: true
            Item {
                id: hold
                x: (shape.width - width) / 2; y: pw.up ? shape.height - height : 0
                width: pw.cardW; height: pw.cardH
                opacity: Math.max(0, Math.min(1, (pw.t - 0.05) / 0.25))
                transform: Translate { y: (1 - Math.min(1, pw.kh)) * (pw.up ? 60 : -60) }
            }
        }
    }
}
