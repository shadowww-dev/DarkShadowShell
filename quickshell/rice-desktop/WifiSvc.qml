pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Wi-Fi through NetworkManager (nmcli), for the Wi-Fi card of the bar (CardWifi.qml). V8.20: it lives on its own, so a
// network goes on connecting when you close the card. It only asks while a card shows it (users).
Singleton {
    id: wf
    property int users: 0
    onUsersChanged: if (users > 0) { refresh(); details() }
    property bool radio: true
    property var nets: []
    property var known: ({})
    property string askFor: ""
    property string busyFor: ""
    property string msg: ""
    function split(line) {                 // nmcli -t: fields split by ":", a ":" inside a field is "\:"
        const out = []
        let cur = ""
        for (let i = 0; i < line.length; i++) {
            const c = line[i]
            if (c === "\\" && i + 1 < line.length) { cur += line[i + 1]; i++ }
            else if (c === ":") { out.push(cur); cur = "" }
            else cur += c
        }
        out.push(cur)
        return out
    }
    property int emptyN: 0
    function parse(text) {
        const parts = text.split("@@\n")
        if (parts.length < 3) return          // nmcli was cut off (timeout / hiccup): keep what is shown
        const best = {}
        const lines = (parts[0] || "").split("\n")
        for (let i = 0; i < lines.length; i++) {
            if (lines[i] === "") continue
            const f = split(lines[i])
            const ssid = f[1]
            if (!ssid) continue
            const n = { ssid: ssid, active: f[0] === "*", signal: parseInt(f[2]) || 0, secure: (f[3] || "") !== "" && f[3] !== "--" }
            const o = best[ssid]
            if (!o || n.active || (!o.active && n.signal > o.signal)) best[ssid] = n
        }
        radio = ((parts[1] || "").trim() !== "disabled")
        const k = {}
        const kl = (parts[2] || "").split("\n")
        for (let i = 0; i < kl.length; i++) { const f = split(kl[i]); if (f[1] === "802-11-wireless" || f[1] === "wifi") k[f[0]] = true }
        known = k
        const list = Object.keys(best).map(function(s) { const n = best[s]; n.known = k[s] === true; return n })
        list.sort(function(a, b) { return a.active !== b.active ? (a.active ? -1 : 1) : b.signal - a.signal })
        // NetworkManager answers with an empty list for a moment while it scans or connects: keep the last list
        // for a few reads instead of showing "no networks" (that was the list that sometimes went blank)
        if (list.length === 0 && nets.length > 0 && radio && emptyN < 3) { emptyN++; return }
        emptyN = 0
        // V4.94: the list is made again only when something in it changed, and never while you type a password:
        // every read (each 5 s) made all the rows again, which emptied the password field while you typed
        if (askFor !== "") return
        const js = JSON.stringify(list)
        if (js === netsJs) return
        netsJs = js
        nets = list
    }
    property string netsJs: ""
    property string pw: ""              // the password you type (kept here, not in a row that could be made again)

    Process {
        id: stateProc
        command: ["bash", "-c", "timeout 8 nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list 2>/dev/null; echo '@@'; timeout 4 nmcli radio wifi 2>/dev/null; echo '@@'; timeout 4 nmcli -t -f NAME,TYPE connection show 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: wf.parse(text) }
    }
    Process {
        id: act
        stderr: StdioCollector { id: actErr }
        onExited: function(code) {
            wf.busyFor = ""
            if (code === 0) { wf.msg = ""; wf.askFor = ""; Sfx.play("done") }
            else if (code === 124) { wf.msg = Tr.t("Timed out. Try again"); Sfx.play("remove") }
            else {
                const e = (actErr.text || "").trim()
                wf.msg = /secrets were required|password|802-1x|auth/i.test(e) ? Tr.t("Wrong password, or the network needs a different login") : (e !== "" ? e.split("\n")[0].replace(/^Error: /, "") : Tr.t("Could not connect"))
                Sfx.play("remove")
            }
            refreshTimer.restart()
        }
    }
    // one action at a time; a stuck one (nmcli waiting for a network) is stopped after 45 s so the next click always works
    function nm(args, label) {
        if (act.running) { act.signal(15); return }   // stop the stuck one; the next click goes through
        act.command = ["timeout", "45", "nmcli"].concat(args); busyFor = label || ""; act.running = true
    }
    // a saved profile can be named differently than its network ("Home 1"): fall back to connecting by SSID
    function nmKnown(ssid) {
        if (act.running) { act.signal(15); return }
        act.command = ["bash", "-c", "e=$(timeout 45 nmcli connection up id \"$1\" 2>&1); r=$?; if [ $r -ne 0 ] && echo \"$e\" | grep -qiE 'not (a )?(valid|found)|unknown connection|no such'; then timeout 45 nmcli dev wifi connect \"$1\"; exit $?; fi; [ $r -ne 0 ] && echo \"$e\" >&2; exit $r", "x", ssid]
        busyFor = ssid; act.running = true
    }
    function refresh() { if (!stateProc.running) stateProc.running = true }
    Timer { id: refreshTimer; interval: 700; onTriggered: wf.refresh() }
    Timer { interval: 5000; running: wf.users > 0; repeat: true; onTriggered: wf.refresh() }

    function connect(n, pw) {
        msg = ""
        if (n.known || !n.secure) nmKnown(n.ssid)
        else nm(["dev", "wifi", "connect", n.ssid, "password", pw], n.ssid)
    }
    function pick(n) {
        if (n.active) return
        if (!n.known && n.secure) { askFor = askFor === n.ssid ? "" : n.ssid; msg = ""; return }
        askFor = ""
        if (!n.known && !n.secure) nm(["dev", "wifi", "connect", n.ssid], n.ssid)
        else connect(n)
    }
    function rescan() { Quickshell.execDetached(["nmcli", "dev", "wifi", "rescan"]); refreshTimer.interval = 1800; refreshTimer.restart() }


    function power(on) { radio = on; nm(["radio", "wifi", on ? "on" : "off"], ""); if (on) rescan() }
    function leave(n) { nm(n.active ? ["connection", "down", "id", n.ssid] : ["connection", "delete", "id", n.ssid], n.ssid) }
    readonly property var now: { for (const n of nets) if (n.active) return n; return null }

    // ---------- the connection in numbers (the Details tab) ----------
    property var info: ({})
    function details() { if (!infoP.running) infoP.running = true }
    Timer { interval: 10000; running: wf.users > 0; repeat: true; onTriggered: wf.details() }
    Process {
        id: infoP
        command: ["bash", "-c", "d=$(ip route show default 2>/dev/null | sed -n 's/.* dev \\([^ ]*\\).*/\\1/p' | head -1); echo \"dev=$d\"; [ -n \"$d\" ] && { echo \"ip=$(ip -4 -o addr show dev \"$d\" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1)\"; echo \"gw=$(ip route show default 2>/dev/null | awk '{print $3}' | head -1)\"; echo \"mac=$(cat /sys/class/net/$d/address 2>/dev/null)\"; [ -d /sys/class/net/$d/wireless ] && echo wifi=1; }; timeout 4 nmcli -t -f IN-USE,FREQ,RATE,SECURITY dev wifi list --rescan no 2>/dev/null | grep '^\\*' | head -1 | sed 's/^/ap=/'; echo \"dns=$(grep -m1 ^nameserver /etc/resolv.conf 2>/dev/null | awk '{print $2}')\""]
        stdout: StdioCollector { onStreamFinished: {
            const o = {}
            text.split("\n").forEach(function(l) { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim() })
            if (o.ap) { const f = wf.split(o.ap); o.freq = parseInt(f[1]) || 0; o.rate = f[2] || ""; o.sec = f[3] || "" }
            wf.info = o
        } }
    }
}
