pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V8.20: the brightness of the screen. The brightness keys (rice-media) write it to ~/.cache/rice/osd-bright, and the island
// of the bar (or the pill at the bottom) shows it, as with the volume: no notification.
Singleton {
    id: br
    property int pct: -1                         // -1: this computer has no brightness to set
    signal keyed()                               // a key was pressed: show it
    Trigger { name: "osd-bright"; onFired: function(o) { const p = parseInt(o.split(/\s+/)[1]); if (!isNaN(p)) { br.pct = p; br.keyed() } } }
    property bool held: false                    // a slider is being dragged: do not read it back meanwhile
    function put(v) {
        const p = Math.max(1, Math.min(100, Math.round(v)))
        if (p === pct) return
        pct = p; if (!setP.running) go()
    }
    property int sent: -1
    function go() { sent = pct; setP.command = ["brightnessctl", "-q", "set", pct + "%"]; setP.running = true }
    // one at a time, so a drag does not start dozens of programs; the last value always arrives
    Process { id: setP; onExited: if (br.sent !== br.pct) br.go() }
    function read() { if (!held && !setP.running && !getP.running) getP.running = true }
    Process {
        id: getP
        command: ["bash", "-c", "command -v brightnessctl >/dev/null && [ -n \"$(ls ${RICE_BACKLIGHT:-/sys/class/backlight} 2>/dev/null)\" ] && brightnessctl -m 2>/dev/null | head -1 | cut -d, -f4 | tr -d %"]
        stdout: StdioCollector { onStreamFinished: { const p = parseInt(text); if (!br.held && !setP.running) br.pct = isNaN(p) ? -1 : p } }
    }
}
