import QtQuick

// Desktop widget "Internet" (V8.20): how fast data comes and goes right now, with the last two minutes drawn behind it
Item {
    id: nw
    property var pal: null
    property real bg: 1
    property bool running: true
    readonly property color fg: pal ? pal.fg : "white"
    readonly property color fg3: pal ? pal.fg3 : "gray"
    readonly property color acc: pal ? pal.primary : "#9ec9bd"
    readonly property color acc2: pal ? pal.tertiary : "#c9a49e"
    StatsHold { on: nw.running && !Look.covered }
    // [number, unit]
    function sp(b) { b = b || 0; return b >= 1048576 ? [(b / 1048576).toFixed(b >= 104857600 ? 0 : 1), "MB/s"] : [String(Math.round(b / 1024)), "kB/s"] }
    readonly property var rx: Stats.hist.rx || []
    readonly property var tx: Stats.hist.tx || []
    readonly property real peak: Math.max(65536, Math.max.apply(null, rx.concat(tx).concat([0]))) * 1.08
    Card { id: cd; anchors.fill: parent; k: nw.bg; pal: nw.pal }
    Item { x: 0; y: 76; width: parent.width; height: parent.height - y; clip: true
        Item { width: parent.width; height: parent.height
            Sparkline { anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; anchors.bottomMargin: 12; values: nw.rx; peak: nw.peak; color: nw.acc }
            Sparkline { anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; anchors.bottomMargin: 12; values: nw.tx; peak: nw.peak; color: nw.acc2 } } }
    Repeater { model: 2
        delegate: Row { id: one; required property int index; readonly property bool down: index === 0; readonly property var v: nw.sp(down ? Stats.st.rx : Stats.st.tx)
            x: down ? 18 : nw.width / 2 + 6; y: 18; spacing: 11
            Item { width: 42; height: 42; anchors.verticalCenter: parent.verticalCenter
                Blob { anchors.fill: parent; kind: Look.shape; color: one.down ? nw.acc : nw.acc2
                    // it turns while data moves
                    SlowSpin { turn: one.down ? 360 : -360; period: 9000; running: nw.running && !Look.covered && (one.down ? Stats.st.rx : Stats.st.tx) > 20480 } }
                MIcon { anchors.centerIn: parent; size: 20; name: one.down ? "south" : "north"; glyph: String.fromCodePoint(one.down ? 0xF0045 : 0xF005D); color: nw.pal ? (one.down ? nw.pal.inkOn : nw.pal.inkTertiary) : "black" } }
            Column { anchors.verticalCenter: parent.verticalCenter; spacing: -2
                Row { spacing: 4
                    T { id: num; kind: "number"; text: one.v[0]; font.pixelSize: 25; font.weight: Font.Bold; color: nw.fg }
                    T { anchors.baseline: num.baseline; text: one.v[1]; font.pixelSize: 11; color: nw.fg3 } }
                T { text: one.down ? Tr.t("Down") : Tr.t("Up"); font.pixelSize: 11; color: nw.fg3 } } } }
}
