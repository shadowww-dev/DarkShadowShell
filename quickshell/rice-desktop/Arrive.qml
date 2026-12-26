import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// V9.1.2: coming back from the lock screen. While the screen is locked this lies over the desktop with nothing but your wallpaper
// on it, the same picture the lock screen ends on. When the password was right it opens (arrive.frag), the bar comes down and
// the widgets flow in. The lock screen writes "TIME lock" and "TIME go" to ~/.cache/rice/arrive.
// It can never stay in your way: the pointer or a key only reach it when nothing is locked, and they open it too.
PanelWindow {
    id: ar
    property string wallpaper: ""
    property bool open: false
    property bool going: false
    property real t: 0
    signal lockedNow()
    signal back()
    readonly property bool shows: pic.status === Image.Ready && !Look.flat
    Trigger { name: "arrive"; fresh: true
        onFired: function(o) {
            const w = o.split(" ")[1] || ""
            if (w === "lock") { ar.stopAll(); pic.source = ar.wallpaper !== "" ? "file://" + ar.wallpaper.split("/").map(encodeURIComponent).join("/") : ""; ar.t = 0; ar.going = false; ar.open = true; ar.lockedNow() }
            else if (w === "go") ar.go()
        } }
    function stopAll() { run.stop(); give.stop() }
    function go() {
        if (!open || going) return
        going = true
        Look.hush(1100)
        give.restart()
        back()
        if (shows) run.restart(); else off()
    }
    function off() { stopAll(); open = false; going = false; t = 0; pic.source = "" }
    NumberAnimation { id: run; target: ar; property: "t"; from: 0; to: 1; duration: 1050; onFinished: ar.off() }
    Timer { id: give; interval: 2600; onTriggered: ar.off() }
    // the lock screen went without a word (it crashed and hyprlock took over ...): nothing is locked any more, so this opens
    Timer { interval: 4000; repeat: true; running: ar.open && !ar.going; onTriggered: if (!look.running) look.running = true }
    Process { id: look; command: ["bash", "-c", "[ -e \"$HOME/.cache/rice/lock-active\" ] || pgrep -x hyprlock >/dev/null || echo free"]
        stdout: StdioCollector { onStreamFinished: if (text.trim() === "free") ar.go() } }

    screen: Mon.screen
    visible: open && (pic.status === Image.Ready || pic.status === Image.Loading) && !Look.flat
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-arrive"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: ar.going ? null : all }
    Item { id: all; anchors.fill: parent }
    MouseArea { anchors.fill: parent; enabled: !ar.going; hoverEnabled: true; onPositionChanged: ar.go(); onPressed: ar.go() }
    Image { id: pic; visible: false; asynchronous: true; cache: false; sourceSize.width: ar.screen ? ar.screen.width : 1920; fillMode: Image.PreserveAspectCrop }
    ShaderEffect {
        anchors.fill: parent
        visible: pic.status === Image.Ready
        fragmentShader: Qt.resolvedUrl("arrive.frag.qsb")
        property var source: pic
        property real t: ar.t
        property real asp: width / Math.max(1, height)
        readonly property real pa: pic.implicitHeight > 0 ? pic.implicitWidth / pic.implicitHeight : asp
        property point sc: pa > asp ? Qt.point(asp / pa, 1) : Qt.point(1, pa / asp)
        property color glow: Look.accentHi
    }
}
