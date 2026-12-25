import QtQuick

// V8.30: the workspaces as letters on small flaps, like the board of a train station: the one you open turns over to your color,
// the ones on the way flip once as you pass, one after another. (The same file in Settings, for the preview.)
Item {
    id: wl
    property int n: 5
    property int act: 0
    property var occ: []
    property int hover: -1
    property real u: 24
    property color acc: "#9ec9bd"
    property color ink: "#10201c"
    property color fg: "white"
    property color dim: "gray"
    property color cont: Qt.rgba(1, 1, 1, 0.13)
    property bool sq: false
    property string family: "sans-serif"
    property int dur: 260
    property int ease: Easing.OutBack
    readonly property real cw: Math.round(u * 1.08)
    width: n * cw; height: u
    property int was: act
    signal passed(int from, int to)
    onActChanged: { const f = was; was = act; passed(f, act) }
    Repeater {
        model: wl.n
        delegate: Item {
            id: fl
            required property int index
            readonly property bool on: wl.act === index
            readonly property bool full: wl.occ[index] === true
            x: index * wl.cw + (wl.cw - width) / 2; width: Math.round(wl.u * 0.94); height: wl.u
            // half turns: even = the letter's own side, odd = your color
            property real turn: on ? 1 : 0
            Component.onCompleted: turn = on ? 1 : 0
            NumberAnimation { id: ta; target: fl; property: "turn"; duration: Math.round(wl.dur * 1.5); easing.type: Easing.InOutCubic }
            SequentialAnimation { id: wait; property int ms: 0; PauseAnimation { duration: wait.ms } ScriptAction { script: ta.restart() } }
            Connections {
                target: wl
                function onPassed(from, to) {
                    const lo = Math.min(from, to), hi = Math.max(from, to)
                    if (fl.index < lo || fl.index > hi) return
                    const now = Math.round(fl.turn), side = Math.abs(now) % 2, want = fl.index === to ? 1 : 0
                    ta.stop(); wait.stop()
                    ta.to = side === want ? now + 2 : now + 1
                    wait.ms = Math.abs(fl.index - from) * Math.round(wl.dur * 0.16)
                    wait.start()
                }
            }
            readonly property real half: ((turn % 2) + 2) % 2                      // 0 .. 2
            readonly property bool back: half > 0.5 && half < 1.5
            Rectangle {
                id: card
                anchors.fill: parent; radius: wl.sq ? 0 : wl.u * 0.3
                color: fl.back ? wl.acc : (fl.full || wl.hover === fl.index ? wl.cont : "transparent")
                border.width: fl.back || fl.full ? 0 : 1; border.color: Qt.rgba(wl.dim.r, wl.dim.g, wl.dim.b, 0.4)
                transform: Rotation { origin.x: card.width / 2; origin.y: card.height / 2; axis { x: 1; y: 0; z: 0 } angle: fl.back ? (fl.half - 1) * 180 : (fl.half > 1 ? fl.half - 2 : fl.half) * 180 }
                Text { anchors.centerIn: parent; text: String.fromCharCode(65 + fl.index); font.family: wl.family; font.pixelSize: Math.max(5, Math.round(wl.u * 0.54)); font.weight: Font.Bold
                    color: fl.back ? wl.ink : (fl.full ? wl.fg : wl.dim) }
                // the fold in the middle, only while it turns
                Rectangle { anchors.centerIn: parent; width: parent.width; height: 1; color: Qt.rgba(0, 0, 0, 0.35); visible: ta.running }
            }
        }
    }
}
