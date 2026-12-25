pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Bluetooth through BlueZ (bluetoothctl, rice-bluetooth), for the Bluetooth card of the bar (CardBluetooth.qml). V8.20: it
// lives on its own, so a device goes on connecting when you close the card. It only asks while a card shows it (users).
Singleton {
    id: bt
    property int users: 0
    onUsersChanged: if (users > 0) refresh()
    property bool radio: true
    property var nets: []
    property string busyFor: ""
    property string msg: ""
    property bool scanning: false
    function parse(text) {
        const lines = text.split("\n")
        const list = []
        for (let i = 0; i < lines.length; i++) {
            const l = lines[i]
            if (l.indexOf("power:") === 0) { radio = l.substring(6).trim() === "yes"; continue }
            const f = l.split("|")
            if (f.length < 6 || f[0] === "") continue
            const paired = f[3].trim() === "yes", conn = f[2].trim() === "yes"
            if (!paired && !conn && f[1].replace(/-/g, ":") === f[0]) continue      // an unnamed device nearby
            list.push({ mac: f[0], name: f[1], active: conn, paired: paired, icon: f[4].trim(), batt: parseInt(f[5]) })
        }
        list.sort(function(a, b) { return a.active !== b.active ? (a.active ? -1 : 1) : (a.paired !== b.paired ? (a.paired ? -1 : 1) : a.name.localeCompare(b.name)) })
        // V4.94: only when something changed (every read made all the rows again: they flashed in every 4 s)
        const js = JSON.stringify(list)
        if (js === netsJs) return
        netsJs = js
        nets = list
    }
    property string netsJs: ""

    Process {
        id: stateProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-bluetooth\" list"]
        stdout: StdioCollector { onStreamFinished: bt.parse(text) }
    }
    Process {
        id: act
        stderr: StdioCollector { id: actErr }
        onExited: function(code) {
            bt.busyFor = ""
            if (code === 0) { bt.msg = ""; Sfx.play("done") }
            else {
                // rice-bluetooth connect: 3 = no Bluetooth audio in PipeWire, 4 = WirePlumber is not running
                bt.msg = code === 3 ? Tr.t("Headphones need PipeWire's Bluetooth audio: install pipewire-audio (Arch), then log in again")
                       : (code === 4 ? Tr.t("Headphones need WirePlumber running: systemctl --user enable --now wireplumber")
                       : Tr.t("Could not connect. Is the device on and close by?"))
                Sfx.play("remove")
            }
            refreshTimer.restart()
        }
    }
    Process { id: scanProc; command: ["bluetoothctl", "--timeout", "12", "scan", "on"]; onExited: bt.scanning = false }
    function sh(cmd, label) { act.command = ["bash", "-c", cmd]; busyFor = label || ""; act.running = true }
    function refresh() { if (!stateProc.running) stateProc.running = true }
    Timer { id: refreshTimer; interval: 700; onTriggered: bt.refresh() }
    Timer { interval: 4000; running: bt.users > 0; repeat: true; onTriggered: bt.refresh() }

    function pick(n) {
        msg = ""
        if (n.active) return
        // rice-bluetooth connect: stops searching first, trusts the device, checks it stays connected (tries again)
        if (scanProc.running) scanProc.running = false
        sh("\"$HOME/.local/bin/rice-bluetooth\" connect " + n.mac, n.mac)
    }
    function scan() { if (scanning) return; scanning = true; scanProc.running = true; refreshTimer.interval = 2500; refreshTimer.restart() }
    function power(on) { radio = on; sh((on ? "rfkill unblock bluetooth; " : "") + "bluetoothctl power " + (on ? "on" : "off"), ""); if (on) scan() }
    function iconOf(n) {
        const i = n.icon
        if (i.indexOf("headphone") >= 0 || i.indexOf("headset") >= 0) return ["headphones", 0xF02CB]
        if (i.indexOf("audio") >= 0) return ["speaker", 0xF04C3]
        if (i.indexOf("keyboard") >= 0) return ["keyboard", 0xF030C]
        if (i.indexOf("mouse") >= 0) return ["mouse", 0xF037D]
        if (i.indexOf("gaming") >= 0) return ["sports_esports", 0xF0297]
        if (i.indexOf("phone") >= 0) return ["smartphone", 0xF011C]
        if (i.indexOf("computer") >= 0) return ["computer", 0xF0379]
        return ["bluetooth", 0xF00AF]
    }


    function drop(n) { msg = ""; sh(n.active ? "bluetoothctl disconnect " + n.mac : "bluetoothctl remove " + n.mac, n.mac) }
    readonly property var mine: nets.filter(function(n) { return n.paired || n.active })
    readonly property var near: nets.filter(function(n) { return !n.paired && !n.active })
    readonly property var now: { for (const n of nets) if (n.active) return n; return null }
}
