import Quickshell
import Quickshell.Io
import QtQuick

// Desktop widget "Photo" (V8.20): a picture of yours in a soft shape, or all of a folder one after another. A click shows the
// next one. (Which: Settings > Desktop > Widgets; until then your Pictures folder.)
Item {
    id: ph
    property var pal: null
    property real bg: 1
    property bool running: true
    property string shape: ""
    property string photo: ""                // a picture or a folder; "" = the Pictures folder
    property int every: 10                   // minutes; 0 = only with a click
    property var files: []
    property int at: 0
    property bool flip: false
    function show(i) { if (!files.length) return; at = (i + files.length) % files.length; const s = "file://" + files[at].split("/").map(encodeURIComponent).join("/"); if (flip) a.source = s; else b.source = s; flip = !flip }
    onPhotoChanged: look.restart()
    Timer { id: look; interval: 80; running: true; onTriggered: if (!lsP.running) lsP.running = true }
    Process { id: lsP
        command: ["bash", "-c", "p=\"$1\"; [ -n \"$p\" ] || p=\"$(xdg-user-dir PICTURES 2>/dev/null)\"; [ -n \"$p\" ] && [ \"$p\" != \"$HOME\" ] || [ -n \"$1\" ] || p=\"$HOME/Pictures\"; p=\"${p/#\\~/$HOME}\"; if [ -f \"$p\" ]; then echo \"$p\"; elif [ -d \"$p\" ]; then find \"$p\" -maxdepth 2 -not -path '*/.*' -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | shuf -n 200; fi", "_", ph.photo]
        stdout: StdioCollector { onStreamFinished: { ph.files = text.split("\n").filter(function(x) { return x !== "" }); ph.show(0) } } }
    Timer { interval: Math.max(1, ph.every) * 60000; repeat: true; running: ph.running && ph.every > 0 && ph.files.length > 1; onTriggered: ph.show(ph.at + 1) }
    readonly property string kind: shape !== "" ? shape : Look.shape
    // a frame in your color, a little turned against the picture
    Blob { anchors.fill: parent; kind: ph.kind; color: ph.pal ? ph.pal.primary : "white"; opacity: ph.bg; rotation: 9
        SlowSpin { turn: -360; period: 150000; running: ph.running && !Look.covered && ph.kind !== "square" && ph.kind !== "circle" } }
    Item { id: pics; anchors.fill: parent; anchors.margins: parent.width * 0.045
        ShapeImage { id: a; anchors.fill: parent; kind: ph.kind; empty: ph.pal ? ph.pal.shapeFill : "#333"; fallbackIcon: "image"; fallbackGlyph: String.fromCodePoint(0xF02E9); fallbackColor: ph.pal ? ph.pal.fg3 : "gray"
            opacity: ph.flip && b.loaded !== "" ? 0 : 1; scale: ph.flip ? 1.06 : 1; Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } } Behavior on scale { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } } }
        ShapeImage { id: b; anchors.fill: parent; kind: ph.kind; empty: "transparent"; fallbackColor: "transparent"
            opacity: ph.flip ? 1 : 0; scale: ph.flip ? 1 : 1.06; Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } } Behavior on scale { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } } }
        T { visible: ph.files.length === 0 && !lsP.running; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.66; width: parent.width * 0.66; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; text: Tr.t("No pictures here yet"); font.pixelSize: 12; color: ph.pal ? ph.pal.fg3 : "gray" }
        MouseArea { id: pm; anchors.fill: parent; cursorShape: ph.files.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (ph.files.length > 1) { Sfx.play("click"); ph.show(ph.at + 1) } }
        scale: pm.pressed && ph.files.length > 1 ? 0.96 : 1; Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } } }
}
