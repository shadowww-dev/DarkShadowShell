import QtQuick

// Desktop widget "Countdown" (V8.20): the days to a date of yours (Settings > Desktop > Widgets), or to the next holiday; the ring
// closes as the day comes
Item {
    id: cw
    property var pal: null
    property real bg: 1
    property bool running: true
    property string day: ""                 // "YYYY-MM-DD"; "" = the next holiday
    property string title: ""
    property string shape: ""
    property var now: new Date()
    Timer { interval: 60000; running: cw.running; repeat: true; onTriggered: cw.now = new Date() }
    onRunningChanged: if (running) now = new Date()
    readonly property var goal: {
        const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(day)
        if (m) return [new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])), title !== "" ? title : Tr.t("Your day")]
        const h = Holi.next(cw.now, false); return h ? [h[0], h[1]] : [cw.now, ""]
    }
    readonly property int togo: Holi.days(now, goal[0])
    readonly property color ink: pal ? (bg > 0.02 ? pal.inkOn : pal.fg) : "black"
    readonly property color line: pal ? pal.primary : "white"
    WavyArc { anchors.fill: parent; thick: 5; waves: 22; value: Math.max(0.03, Math.min(1, 1 - cw.togo / (cw.togo > 100 ? 365 : 60))); moving: false; color: cw.line; track: cw.pal ? cw.pal.track : "#444" }
    Blob { id: b; anchors.centerIn: parent; width: parent.width * 0.82; height: width; kind: cw.shape !== "" ? cw.shape : Look.shape; color: cw.pal ? (cw.bg > 0.02 ? cw.pal.primary : "transparent") : "white"
        SlowSpin { turn: 360; period: 120000; running: cw.running && !Look.covered && b.kind !== "circle" && b.kind !== "square" } }
    Column { anchors.centerIn: parent; width: b.width * 0.72; spacing: -6
        T { anchors.horizontalCenter: parent.horizontalCenter; kind: "number"; text: cw.togo > 0 ? cw.togo : (cw.togo === 0 ? "0" : "+" + (-cw.togo)); font.pixelSize: Math.round(cw.width * (cw.togo > 999 ? 0.2 : 0.29)); font.weight: Font.Bold; color: cw.ink }
        T { anchors.horizontalCenter: parent.horizontalCenter; text: cw.togo === 1 ? Tr.t("day") : (cw.togo === 0 ? Tr.t("today") : Tr.t("days")); font.pixelSize: Math.round(cw.width * 0.062); font.weight: Font.Bold; font.letterSpacing: 1; color: cw.ink; opacity: 0.75 }
        Item { width: 1; height: 12 }
        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; lineHeight: 0.95; text: cw.goal[1]; font.pixelSize: Math.round(cw.width * 0.068); font.weight: Font.DemiBold; color: cw.ink } }
}
