import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root
    property var cfg: ({ widgets: {}, clock: {}, dock: {}, lock: {} })
    property string cfgText: ""
    property string wallpaper: ""
    property bool locked: false
    readonly property string home: Quickshell.env("HOME")
    // the screen the shell lives on (Settings > System > Screen > Main screen)
    // the widgets' screen (Settings > Monitors > Widgets on: the main one unless you chose another)
    readonly property var scr: Mon.widgetScreen
    readonly property int sw: scr ? scr.width : 1920
    readonly property int sh: scr ? scr.height : 1080
    readonly property string placement: cfg.clock && cfg.clock.placement ? cfg.clock.placement : "draggable"

    function wc(id) { return cfg.widgets && cfg.widgets[id] ? cfg.widgets[id] : ({}) }
    function on(id) { return wc(id).enabled === true }
    function savePos(id, x, y) {
        Quickshell.execDetached([home + "/.local/bin/desktop-set", "pos", id, String(x), String(y)])
    }

    // ---------------- widget editor ----------------
    readonly property bool editing: cfg.editing === true
    // every widget there is (one frame each in Edit mode); free = free width and height instead of scaling
    readonly property var allWidgets: [
        { id: "visualizer", name: "Visualizer", icon: "\udb85\udc7d", free: true,
          styles: [["bars", "Bars"], ["mirror", "Mirror"], ["wave", "Wave"], ["dots", "Dots"], ["liquid", "Liquid"], ["orb", "Orb"]],
          optKey: "color", opts: [["accent", "Theme color"], ["gradient", "Gradient"], ["rainbow", "Rainbow"], ["mono", "White / black"]], optDefault: "accent" },
        { id: "clock", name: "Clock", icon: "\uf017", styles: [["pen", "Line"], ["bubble", "Bubble"], ["glass", "Glass"], ["fine", "Hair"], ["rail", "Rail"], ["beads", "Beads"], ["expressive", "Expressive"], ["stacked", "Stacked"], ["shape", "Shape"], ["analog", "Analog"]],
          optKey: "font", opts: [["default", "Font: Default"], ["bebas", "Bebas Neue"], ["orbitron", "Orbitron"], ["outfit", "Outfit"],
                                 ["grotesk", "Space Grotesk"], ["unbounded", "Unbounded"], ["shoulders", "Big Shoulders"]], optDefault: "default" },
        { id: "media", name: "Music", icon: "\uf001", card: true },
        { id: "resources", name: "CPU & RAM", icon: "\uf2db", card: true },
        { id: "battery", name: "Battery", icon: "\uf240", card: true },
        { id: "focus", name: "Focus", icon: "\uf017", card: true },
        { id: "sky", name: "Weather", icon: "\uf0c2", card: true },
        { id: "player", name: "Player", icon: "\uf144", card: true },
        { id: "storage", name: "Storage", icon: "\uf0a0", card: true },
        { id: "trio", name: "CPU · GPU · RAM", icon: "\uf2db", card: true },
        { id: "forecast", name: "Forecast", icon: "\uf0c2", card: true },
        { id: "music", name: "Music card", icon: "\uf001", card: true },
        { id: "datepill", name: "Date & time", icon: "\uf017", card: true },
        { id: "week", name: "Week", icon: "\uf073", card: true },
        { id: "count", name: "Countdown", icon: "\uf252", card: true, styles: [["auto", "Your shape"], ["flower", "Flower"], ["cookie", "Cookie"], ["clover", "Clover"], ["sun", "Sun"], ["square", "Square"], ["circle", "Circle"]] },
        { id: "photo", name: "Photo", icon: "\uf03e", card: true, styles: [["auto", "Your shape"], ["flower", "Flower"], ["cookie", "Cookie"], ["clover", "Clover"], ["sun", "Sun"], ["square", "Square"], ["circle", "Circle"]] },
        { id: "world", name: "World clock", icon: "\uf0ac", card: true },
        { id: "net", name: "Internet", icon: "\uf1eb", card: true },
        { id: "words", name: "Big words", icon: "\uf001", styles: [["left", "Left"], ["middle", "Middle"]] },
        { id: "date", name: "Date", icon: "\uf073", card: true,
          styles: [["flower", "Flower"], ["cookie", "Cookie"], ["clover", "Clover"], ["sun", "Sun"], ["square", "Square"], ["circle", "Circle"]] }
    ]
    // V4.93: widgets that were nearly the same are one widget with styles now (its style is which of them shows):
    // [style, widget, name]. A widget of a family that was on stays on; changing the style swaps it in place.
    readonly property var families: ({
        media: [["card", "media", "Card"], ["big", "music", "Big card"], ["player", "player", "Player"]],
        weather: [["sky", "sky", "Now"], ["forecast", "forecast", "Forecast"]],
        resources: [["bars", "resources", "Bars"], ["rings", "trio", "Rings"]],
        date: [["flower", "date", "Flower"], ["cookie", "date", "Cookie"], ["clover", "date", "Clover"], ["sun", "date", "Sun"], ["square", "date", "Square"],
               ["circle", "date", "Circle"], ["pill", "datepill", "Pill"]]
    })
    function famOf(id) { for (const k in families) for (let i = 0; i < families[k].length; i++) if (families[k][i][1] === id || k === id) return k; return "" }
    function rawInfo(id) { for (let i = 0; i < allWidgets.length; i++) if (allWidgets[i].id === id) return allWidgets[i]; return null }
    function famEntry(k, name, icon) { return { id: k, name: name, icon: icon, card: true, styles: families[k].map(function(f) { return [f[0], f[2]] }) } }
    // what the editor's list offers (a family is one entry)
    readonly property var catalog: [rawInfo("visualizer"), rawInfo("clock"), famEntry("media", "Music", "\uf001"),
        famEntry("weather", "Weather", "\uf0c2"), famEntry("date", "Date", "\uf073"), famEntry("resources", "System", "\uf2db"),
        rawInfo("week"), rawInfo("count"), rawInfo("photo"), rawInfo("world"), rawInfo("net"), rawInfo("words"),
        rawInfo("storage"), rawInfo("battery"), rawInfo("focus")]
    // what a widget is in the editor (a member of a family: the family, with its styles)
    function infoOf(id) { const f = famOf(id); if (f !== "") return catalog.filter(function(c) { return c.id === f })[0]; return rawInfo(id) }
    // the widget of a family that is on ("" when none)
    function memberOn(k) { const l = families[k] || []; for (let i = 0; i < l.length; i++) if (on(l[i][1])) return l[i][1]; return "" }
    property var wins: ({})
    function reg(id, w) { const n = Object.assign({}, wins); n[id] = w; wins = n }
    function unreg(id) { if (!wins[id]) return; const n = Object.assign({}, wins); delete n[id]; wins = n }
    function ds(args) { Quickshell.execDetached([home + "/.local/bin/desktop-set"].concat(args.map(function(a) { return String(a) }))) }
    function enabledOf(id) { return id === "clock" ? !!(cfg.clock && cfg.clock.enabled === true) : (families[id] ? memberOn(id) !== "" : on(id)) }
    function styleOf(id) {
        const f = famOf(id)
        if (f !== "") {
            const mid = families[id] ? memberOn(id) : id
            if (mid !== "date") { const m = families[f].filter(function(x) { return x[1] === mid })[0]; return m ? m[0] : families[f][0][0] }
            id = "date"                 // the date: its shape is its own style
        }
        const w = wins[id]
        if (w && w.sty) return w.sty
        if (id !== "clock" && wc(id).style) return wc(id).style
        return id === "clock" ? (cfg.clock && cfg.clock.style ? cfg.clock.style : "expressive") : (id === "visualizer" ? "bars" : (id === "date" ? "flower" : (id === "words" ? "left" : (id === "count" || id === "photo" ? "auto" : ""))))
    }
    // the second choice of a widget (visualizer color, clock font)
    function optOf(id, key, dflt) {
        const w = wins[id]
        if (id === "clock") return cfg.clock && cfg.clock[key] ? cfg.clock[key] : dflt
        if (w && key === "color" && w.vcolor) return w.vcolor
        return wc(id)[key] ? wc(id)[key] : dflt
    }
    // the shape a widget has: its style, "" = your shape
    function shapeFor(id, sty) { const s = sty !== "" ? sty : (wc(id).style || ""); return s === "auto" ? "" : s }
    function setOpt(id, key, v) {
        const w = wins[id]
        if (w && key === "color") w.vcolor = v
        patch(id, (function() { const o = {}; o[key] = v; return o })())
        wset(id, key, v)
    }
    // optimistic local change, the file follows a moment later
    function patch(id, obj) {
        const c = JSON.parse(JSON.stringify(cfg))
        if (id === "clock") c.clock = Object.assign(c.clock || {}, obj)
        else { c.widgets = c.widgets || {}; c.widgets[id] = Object.assign(c.widgets[id] || {}, obj) }
        cfg = c
    }
    function saveGeom(id) {
        const w = wins[id]
        if (!w) return
        const free = id === "visualizer"
        patch(id, free ? { x: Math.round(w.px), y: Math.round(w.py), w: Math.round(w.fw), h: Math.round(w.fh) }
                       : { x: Math.round(w.px), y: Math.round(w.py), scale: Math.round(w.sc * 1000) / 1000 })
        ds(["geom", id, Math.round(w.px), Math.round(w.py), free ? "-" : (Math.round(w.sc * 1000) / 1000), free ? Math.round(w.fw) : "-", free ? Math.round(w.fh) : "-"])
    }
    function wset(id, key, val) { ds(["wset", id, key, val]) }
    function setStyle(id, v) {
        // a family: the widget of that style takes the place of the one that was there; its id comes back
        const f = famOf(id)
        if (f !== "") {
            const to = families[f].filter(function(x) { return x[0] === v })[0]
            if (!to) return id
            const cur = families[id] ? memberOn(id) : id
            if (to[1] !== cur && cur !== "") {
                const cw = wins[cur], g = wc(cur)
                const x = cw ? Math.round(cw.px) : g.x, y = cw ? Math.round(cw.py) : g.y
                removeWidget(cur, true)
                patch(to[1], { enabled: true, x: x, y: y })
                ds(["widget", to[1], "on"])
                if (x !== undefined) ds(["geom", to[1], x, y])
            } else if (cur === "") addWidget(to[1], true)
            if (to[1] === "date") { const dw = wins.date; if (dw) dw.sty = v; patch("date", { style: v }); wset("date", "style", v) }
            return to[1]
        }
        const w = wins[id]
        if (w) w.sty = v
        if (id === "clock") { patch("clock", { style: v }); ds(["clock", "style", v]) }
        else { patch(id, { style: v }); wset(id, "style", v) }
        return id
    }
    // raw: that very widget (a family's key is also the id of one of its widgets: "media", "resources",
    // "date"; without raw that one called itself without end and no widget of those families could be added)
    function addWidget(id, raw) {
        if (!raw && families[id]) { if (memberOn(id) === "") addWidget(families[id][0][1], true); return }
        const w = wins[id]
        let geo = {}
        if (w && id !== "visualizer" && !(id === "clock" ? (cfg.clock && cfg.clock.x !== undefined) : (wc(id).x !== undefined))) {
            // a new widget lands in the middle of the screen
            geo = { x: Math.round((sw - w.dispW) / 2), y: Math.round((sh - w.dispH) / 2) }
        }
        if (id === "clock") { patch("clock", Object.assign({ enabled: true, placement: "draggable" }, geo)); ds(["clock", "enabled", "on"]) }
        else { patch(id, Object.assign({ enabled: true }, geo)); ds(["widget", id, "on"]) }
        if (geo.x !== undefined) ds(["geom", id, geo.x, geo.y])
    }
    function removeWidget(id, raw) {
        if (!raw && families[id]) { families[id].forEach(function(m) { if (on(m[1])) removeWidget(m[1], true) }); return }
        if (id === "clock") { patch("clock", { enabled: false }); ds(["clock", "enabled", "off"]) }
        else { patch(id, { enabled: false }); ds(["widget", id, "off"]) }
    }
    function resetWidget(id) {
        const w = wins[id]
        ds(["reset-widget", id])
        if (w) { w.sc = 1; w.op = 1; w.bgv = 1; w.flp = false; w.px = w.defX; w.py = w.defY; w.fw = w.defW; w.fh = w.defH }
    }
    function resetAll() { ds(["reset-pos"]) }
    function finishEditing() { const c = JSON.parse(JSON.stringify(cfg)); c.editing = false; cfg = c; editSec = ""; ds(["edit", "off"]) }
    // V4.89: Edit mode on one of its tabs (the dock's menu: Edit dock, Add apps, Icons): "dock", "dock-add", "icons"
    property string editSec: ""
    function startEditing(sec) {
        editSec = ""; editSec = sec || ""
        if (!editing) { const c = JSON.parse(JSON.stringify(cfg)); c.editing = true; cfg = c; ds(["edit", "on"]) }
    }
    // desktop-set edit on TAB (Settings > Interface: Dock, Icons): the same, from outside
    readonly property string editTab: cfg.editTab || ""
    onEditingChanged: if (editing && editTab !== "") { editSec = ""; editSec = editTab }
    onEditTabChanged: if (editing && editTab !== "") { editSec = ""; editSec = editTab }
    readonly property var dockRef: dockObj
    // how app icons look (Edit mode > Icons): the icon pack goes to Icons, the rest to the dock
    readonly property var iconCfg: cfg.icons ? cfg.icons : ({})
    Binding { target: Icons; property: "theme"; value: root.iconCfg.theme || "" }

    // V4.96: desktop.json, the flat flag and the theme color are read inside the shell (inotify, plus a slow
    // re-read); before, a bash, a cat and a sed were started every 10 seconds and on every change
    function applyCfg(t) {
        if (t.trim().length === 0 || t === root.cfgText) return
        try {
            const j = JSON.parse(t)
            root.cfgText = t
            root.cfg = j
            Look.blur = j.widgetBlur !== false
            Look.widgetAlpha = j.widgetOpacity !== undefined ? Math.max(0.2, Math.min(1, Number(j.widgetOpacity))) : 1
            // one widget style now: Google (Material You cards in your theme color)
            Look.theme = "google"
            Look.fps = j.fps !== undefined ? Math.max(0, Number(j.fps)) : 30   // V4.95: 30 by default (the slow decorative turns look the same, half the redraws)
            Look.adapt = j.widgetAdapt !== false
        } catch (e) { }
    }
    // a flag file there or not (rice-effects writes them): no program needed to look
    FileView { id: flatF; path: root.home + "/.cache/rice/flat"; printErrors: false; watchChanges: true
        onFileChanged: reload(); onLoaded: root.flatFile = true; onLoadFailed: root.flatFile = false }
    // no blur and no transparency: gaming mode (the flag file), or Minimal mode with solid windows
    property bool flatFile: false
    property bool minSolid: false
    Binding { target: Look; property: "flat"; value: root.flatFile || root.minSolid }
    // V4.92: the theme color is taken the moment the new wallpaper's colors are written (it was read every 10 s with
    // the rest, so the colors came long after the wallpaper); it flows in (Look.qml)
    function setAccent(ac) {
        if (!/^#[0-9a-fA-F]{6}$/.test(ac)) return
        const want = ac.toLowerCase()
        if (Look.accent.toString() !== want) Look.accent = want
        Look.accentReady = true
    }
    Trigger { path: root.home + "/.config/rice/colors.css"; every: 2000
        onContent: function(t) { const r = /@define-color accent *(#[0-9a-fA-F]{6})/.exec(t); if (r) root.setAccent(r[1]) } }
    // desktop.json is read as soon as it changes (no more starting a program 5 times a second to look at it);
    // the flat flag and the accent color every 3 seconds
    // V4.98 Minimal mode (rice-minimal): square corners and plain frames
    Trigger { path: root.home + "/.config/rice/hypr.json"; every: 3000; onContent: function(t) { Look.moveLike(t) } }
    Trigger { path: root.home + "/.config/rice/minimal.json"; every: 3000
        onContent: function(t) {
            let j = {}
            try { j = JSON.parse(t) } catch (e) { j = {} }
            Look.sq = j.on === true
            Look.frame = j.frame === "single" || j.frame === "thin" ? j.frame : "double"
            root.minSolid = j.on === true && j.solid === true && (j.v || 1) >= 2
        } }
    Trigger { path: root.home + "/.config/rice/desktop.json"; every: 1500
        onContent: function(t) { root.applyCfg(t) } }
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: { flatF.reload() }
    }

    // wavy progress (the theme keeps it in settings-app.json)
    Trigger {
        path: root.home + "/.config/rice/settings-app.json"
        every: 4000
        onContent: function(t) {
            let j = {}
            try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { j = {} }
            Look.wavy = j.wavy !== false
            // the language from Settings > System > Languages
            Tr.lang = (typeof j.lang === "string" && /^[a-zA-Z-]{2,6}$/.test(j.lang)) ? j.lang : "en"
            if (typeof j.accentShape === "string" && j.accentShape !== "") Look.shape = j.accentShape
            Look.waveThick = j.progressThick !== undefined ? Math.max(2, Math.min(8, Number(j.progressThick))) : 4
        }
    }
    // V8.20: how see-through the menus and panels are (rice-glass)
    Trigger {
        path: root.home + "/.config/rice/glass.json"
        every: 6000
        onContent: function(t) {
            let j = {}
            try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { j = {} }
            Look.glass = j.alpha !== undefined ? Math.max(0.3, Math.min(1, Number(j.alpha))) : 0.76
            Look.glassBlur = j.blur !== false
        }
    }
    // shell shadows (rice-shadows)
    Trigger {
        path: root.home + "/.config/rice/shadows.json"
        every: 4000
        onContent: function(t) {
            let j = {}
            try { j = t.trim() !== "" ? JSON.parse(t) : {} } catch (e) { j = {} }
            Look.shadowsAll = j.enabled !== false
            Look.shadowBar = j.bar !== false
            Look.shadowPanels = j.panels !== false
            Look.shadowWidgets = j.widgets !== false
            Look.shadowNotif = j.notifications !== false
            Look.shadowSize = j.size !== undefined ? j.size : 18
            Look.shadowStrength = (j.strength !== undefined ? j.strength : 45) / 100
        }
    }

    // the wallpaper comes from the file the wallpaper tools write (inotify: instantly, no process); the awww
    // query is only a safety net for a wallpaper set by something other than this shell
    Trigger { path: root.home + "/.cache/hyprquickpaper-current"; every: 30000
        onContent: function(t) { const w = t.trim(); if (w !== "" && w !== root.wallpaper) root.wallpaper = w } }
    Process {
        id: wpProc
        command: ["bash", "-c", "w=$(awww query 2>/dev/null | grep -o 'image: .*' | head -1 | sed 's/^image: //'); [ -z \"$w\" ] && w=$(cat \"$HOME/.cache/hyprquickpaper-current\" 2>/dev/null); echo \"$w\""]
        stdout: StdioCollector { onStreamFinished: root.wallpaper = text.trim() }
    }
    Timer {
        interval: 180000     // V4.96: 3 minutes (the file above tells at once; this is only for other wallpaper tools)
        running: Look.adapt || Wm.niri || !!(root.placement !== "draggable" && root.cfg.clock && root.cfg.clock.enabled === true)
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!wpProc.running) wpProc.running = true }
    }

    Process {
        id: lockProc
        command: ["bash", "-c", "{ pgrep -x hyprlock >/dev/null || [ -e \"$HOME/.cache/rice/lock-active\" ]; } && echo 1 || echo 0"]
        stdout: StdioCollector { onStreamFinished: root.locked = text.trim() === "1" }
    }
    Timer {
        interval: 2000
        running: !!(root.cfg.clock && root.cfg.clock.onlyLocked === true)
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!lockProc.running) lockProc.running = true }
    }

    // ---- widgets always fade out while windows are open on this screen (no switch since REIMAGINED)
    // (asked: not known yet, right after the start: they wait for the answer instead of showing up over your windows)
    property bool busy: false
    property bool asked: false
    Timer { interval: 1500; running: !root.asked; onTriggered: root.asked = true }
    Binding { target: Desk; property: "shown"; value: root.asked && (!root.busy || root.editing || root.locked) }
    Binding { target: Desk; property: "edge"; value: mainBar.bc.position || "top" }
    Binding { target: Look; property: "covered"; value: (!Desk.awake || root.editing) && !root.locked }
    Process {
        id: busyProc
        command: ["bash", "-c", "exec \"$HOME/.local/bin/rice-watch\" \"$1\"", "_", root.scr ? root.scr.name : ""]
        // always on: everything the shell listens for in the background, in one process (rice-watch)
        // (it only listens to the window manager's events): hiding and the widgets' motion use it
        running: true
        stdout: SplitParser { onRead: function(line) { root.busy = line.trim() === "1"; root.asked = true } }
        onRunningChanged: if (!running) { root.busy = false; watchT.restart() }
    }
    Timer { id: watchT; interval: 3000; onTriggered: busyProc.running = true }

    // ---- the desktop menu (right-click the desktop). Made before the widgets, so they stay on top of its catcher
    DeskMenu { editing: root.editing; holes: Object.keys(root.wins).map(function(k) { return root.wins[k] }).filter(function(w) { return w && w.passive !== true }) }

    // ---- clock
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: !!(root.cfg.clock && root.cfg.clock.enabled === true && (root.cfg.clock.onlyLocked !== true || root.locked || root.editing))
        WidgetWindow {
            id: clockWin
            wid: "clock"
            wc: root.placement === "draggable" ? (root.cfg.clock ? root.cfg.clock : ({})) : ({})
            draggable: root.placement === "draggable"
            editing: root.editing
            fixed: clk.masked
            active: !!(root.cfg.clock && root.cfg.clock.enabled === true && (root.cfg.clock.onlyLocked !== true || root.locked || root.editing))
            bw: root.sw
            bh: root.sh
            cw: clk.natW
            ch: clk.natH
            // never moved: in the middle, a little above the center of the screen
            defX: clk.spot ? Math.round(clk.spot.x * root.sw - cw / 2) : root.placement === "draggable" || clk.fx < 0 ? Math.round((root.sw - cw) / 2) : Math.round(Math.max(30, Math.min(root.sw - cw - 30, clk.fx * root.sw - cw / 2)))
            defY: clk.spot ? Math.round(clk.spot.y * root.sh - ch / 2) : root.placement === "draggable" || clk.fy < 0 ? Math.round(root.sh * 0.23) : Math.round(Math.max(60, Math.min(root.sh - ch - 30, clk.fy * root.sh - ch / 2)))
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg("clock", clockWin)
            Component.onDestruction: root.unreg(wid)
            ClockWidget {
                id: clk
                anchors.fill: parent
                clockStyle: clockWin.sty !== "" ? clockWin.sty : (root.cfg.clock && root.cfg.clock.style ? root.cfg.clock.style : "expressive")
                mode: root.placement
                wallpaper: root.wallpaper
                bw: root.sw
                bh: root.sh
                pal: clockWin.pal
                fontKey: root.cfg.clock && root.cfg.clock.font ? root.cfg.clock.font : "default"
                readonly property var kc: root.cfg.clock || ({})
                stack: kc.stack === true; tall: kc.tall !== undefined ? kc.tall : 2; tint: kc.tint || "accent"; behind: kc.depth !== false
                ox: clockWin.px; oy: clockWin.py; osc: clockWin.sc; gone: clockWin.gone
            }
        }
    }

    // ---- widgets (positions, sizes and looks come from the widget editor)
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("media")
        WidgetWindow {
            id: mediaWin
            wid: "media"; wc: root.wc("media"); active: root.on("media"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 400; ch: 120; defX: root.sw - 440; defY: 60
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, mediaWin)
            Component.onDestruction: root.unreg(wid)
            MediaWidget { anchors.fill: parent; pal: mediaWin.pal; bg: mediaWin.bgv; running: root.on("media") && Desk.awake }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("resources")
        WidgetWindow {
            id: resWin
            wid: "resources"; wc: root.wc("resources"); active: root.on("resources"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 160; ch: 380; defX: 40; defY: root.sh - 440
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, resWin)
            Component.onDestruction: root.unreg(wid)
            ResourcesWidget { anchors.fill: parent; pal: resWin.pal; running: root.on("resources") && Desk.awake; bg: resWin.bgv }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("battery")
        WidgetWindow {
            id: batWin
            wid: "battery"; wc: root.wc("battery"); active: root.on("battery"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 280; ch: 110; defX: 40; defY: 520
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, batWin)
            Component.onDestruction: root.unreg(wid)
            BatteryWidget { anchors.fill: parent; pal: batWin.pal; running: root.on("battery") && Desk.awake; bg: batWin.bgv }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("focus")
        WidgetWindow {
            id: focusWin
            wid: "focus"; wc: root.wc("focus"); active: root.on("focus"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 260; ch: 300; defX: 800; defY: 200
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, focusWin)
            Component.onDestruction: root.unreg(wid)
            FocusWidget {
                anchors.fill: parent; pal: focusWin.pal; bg: focusWin.bgv
                focusMin: root.wc("focus").focus !== undefined ? root.wc("focus").focus : 25
                onSetFocus: function(m) { root.patch("focus", { focus: m }); root.wset("focus", "focus", m) }
            }
        }
    }
    // ---------- V8.20: the week, a countdown, a photo, the world clock, the internet, big words ----------
    LazyLoader { active: root.on("week")
        WidgetWindow {
            id: weekWin
            wid: "week"; wc: root.wc("week"); active: root.on("week"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 440; ch: 122; defX: 40; defY: 430
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, weekWin)
            Component.onDestruction: root.unreg(wid)
            WeekWidget { anchors.fill: parent; pal: weekWin.pal; bg: weekWin.bgv; running: root.on("week") && Desk.awake }
        }
    }
    LazyLoader { active: root.on("count")
        WidgetWindow {
            id: countWin
            wid: "count"; wc: root.wc("count"); active: root.on("count"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 210; ch: 210; defX: root.sw - 280; defY: 90
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, countWin)
            Component.onDestruction: root.unreg(wid)
            CountWidget { anchors.fill: parent; pal: countWin.pal; bg: countWin.bgv; running: root.on("count") && Desk.awake; shape: root.shapeFor("count", countWin.sty); day: root.wc("count").day || ""; title: root.wc("count").title || "" }
        }
    }
    LazyLoader { active: root.on("photo")
        WidgetWindow {
            id: photoWin
            wid: "photo"; wc: root.wc("photo"); active: root.on("photo"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 260; ch: 260; defX: root.sw - 600; defY: 80
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, photoWin)
            Component.onDestruction: root.unreg(wid)
            PhotoWidget { anchors.fill: parent; pal: photoWin.pal; bg: photoWin.bgv; running: root.on("photo") && Desk.awake; shape: root.shapeFor("photo", photoWin.sty); photo: root.wc("photo").photo || ""; every: root.wc("photo").every !== undefined ? root.wc("photo").every : 10 }
        }
    }
    LazyLoader { active: root.on("world")
        WidgetWindow {
            id: worldWin
            wid: "world"; wc: root.wc("world"); active: root.on("world"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: Math.ceil(worldW.wantW); ch: 182; defX: 40; defY: 570
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, worldWin)
            Component.onDestruction: root.unreg(wid)
            WorldWidget { id: worldW; anchors.fill: parent; pal: worldWin.pal; bg: worldWin.bgv; running: root.on("world") && Desk.awake; cities: root.wc("world").cities || "london,newyork,tokyo" }
        }
    }
    LazyLoader { active: root.on("net")
        WidgetWindow {
            id: netWin
            wid: "net"; wc: root.wc("net"); active: root.on("net"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 330; ch: 150; defX: root.sw - 370; defY: root.sh - 220
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, netWin)
            Component.onDestruction: root.unreg(wid)
            NetWidget { anchors.fill: parent; pal: netWin.pal; bg: netWin.bgv; running: root.on("net") && Desk.awake }
        }
    }
    LazyLoader { active: root.on("words")
        WidgetWindow {
            id: wordsWin
            wid: "words"; wc: root.wc("words"); active: root.on("words"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 760; ch: 280; defX: 80; defY: 120
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, wordsWin)
            Component.onDestruction: root.unreg(wid)
            WordsWidget { anchors.fill: parent; pal: wordsWin.pal; bg: wordsWin.bgv; running: root.on("words") && Desk.awake; middle: (wordsWin.sty !== "" ? wordsWin.sty : (root.wc("words").style || "left")) === "middle" }
        }
    }
    // audio visualizer: see-through, at the bottom of the screen by default, never takes clicks
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("date")
        WidgetWindow {
            id: dateWin
            wid: "date"; wc: root.wc("date"); active: root.on("date"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 190; ch: 190; defX: 290; defY: 140
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, dateWin)
            Component.onDestruction: root.unreg(wid)
            DateWidget { anchors.fill: parent; pal: dateWin.pal; bg: dateWin.bgv; running: root.on("date") && Desk.awake
                shape: dateWin.sty !== "" ? dateWin.sty : (root.wc("date").style || "flower") }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("sky")
        WidgetWindow {
            id: skyWin
            wid: "sky"; wc: root.wc("sky"); active: root.on("sky"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 260; ch: 340; defX: 40; defY: 60
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, skyWin)
            Component.onDestruction: root.unreg(wid)
            SkyWidget { anchors.fill: parent; pal: skyWin.pal; bg: skyWin.bgv; running: root.on("sky") && Desk.awake }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("player")
        WidgetWindow {
            id: playerWin
            wid: "player"; wc: root.wc("player"); active: root.on("player"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 320; ch: Math.ceil(plW.wantH); defX: root.sw - 360; defY: root.sh - 580
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, playerWin)
            Component.onDestruction: root.unreg(wid)
            PlayerWidget { id: plW; anchors.fill: parent; words: root.wc("player").words !== false; onSetWords: function(v) { root.patch("player", { words: v }); root.wset("player", "words", v ? "on" : "off") }
                pal: playerWin.pal; bg: playerWin.bgv; running: root.on("player") && Desk.awake }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("storage")
        WidgetWindow {
            id: storageWin
            wid: "storage"; wc: root.wc("storage"); active: root.on("storage"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 330; ch: 76; defX: 660; defY: 440
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, storageWin)
            Component.onDestruction: root.unreg(wid)
            StorageWidget { anchors.fill: parent; pal: storageWin.pal; bg: storageWin.bgv; running: root.on("storage") && Desk.awake }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("trio")
        WidgetWindow {
            id: trioWin
            wid: "trio"; wc: root.wc("trio"); active: root.on("trio"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 330; ch: 104; defX: 660; defY: 530
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, trioWin)
            Component.onDestruction: root.unreg(wid)
            TrioWidget { anchors.fill: parent; pal: trioWin.pal; bg: trioWin.bgv; running: root.on("trio") && Desk.awake }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("forecast")
        WidgetWindow {
            id: forecastWin
            wid: "forecast"; wc: root.wc("forecast"); active: root.on("forecast"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: 360; ch: 240; defX: root.sw - 400; defY: 90
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, forecastWin)
            Component.onDestruction: root.unreg(wid)
            ForecastWidget { anchors.fill: parent; pal: forecastWin.pal; bg: forecastWin.bgv; running: root.on("forecast") && Desk.awake }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("music")
        WidgetWindow {
            id: musicWin
            wid: "music"; wc: root.wc("music"); active: root.on("music"); editing: root.editing
            // it grows when you open the lyrics
            bw: root.sw; bh: root.sh; cw: 420; ch: Math.ceil(musW.wantH); defX: 40; defY: root.sh - 520
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, musicWin)
            Component.onDestruction: root.unreg(wid)
            MusicCardWidget { id: musW; anchors.fill: parent; pal: musicWin.pal; bg: musicWin.bgv; running: root.on("music") && Desk.awake }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("datepill")
        WidgetWindow {
            id: datepillWin
            wid: "datepill"; wc: root.wc("datepill"); active: root.on("datepill"); editing: root.editing
            bw: root.sw; bh: root.sh; cw: Math.max(160, Math.ceil(dpW.wantW)); ch: 52; defX: 40; defY: 300
            onMoved: function(id, x, y) { root.savePos(id, x, y) }
            Component.onCompleted: root.reg(wid, datepillWin)
            Component.onDestruction: root.unreg(wid)
            DatePillWidget { id: dpW; anchors.fill: parent; pal: datepillWin.pal; bg: datepillWin.bgv; running: root.on("datepill") && Desk.awake }
        }
    }
    // made only while it is on (an off widget takes no memory)
    LazyLoader { active: root.on("visualizer")
        WidgetWindow {
            id: vizWin
            wid: "visualizer"; wc: root.wc("visualizer"); active: root.on("visualizer"); editing: root.editing
            free: true; passive: true
            bw: root.sw; bh: root.sh
            defW: root.sw; defH: 180; defX: 0; defY: root.sh - 180
            Component.onCompleted: root.reg(wid, vizWin)
            Component.onDestruction: root.unreg(wid)
            // V6.84: on any screen edge. Left and right are the bottom one turned on its side (the bars grow out of
            // that edge); the orb stays upright
            readonly property string edge: root.optOf("visualizer", "edge", vizWin.flp ? "top" : "bottom")
            readonly property bool side: (edge === "left" || edge === "right") && style0 !== "orb"
            readonly property string style0: vizWin.sty !== "" ? vizWin.sty : "bars"
            // the edge changed somewhere else (Settings > Desktop): the window moves to that edge, as thick as before
            onEdgeChanged: Qt.callLater(vizWin.fitEdge)
            function fitEdge() {
                if (vizWin.dragging) return
                const e = vizWin.edge, sd = e === "left" || e === "right", sw = root.sw, sh = root.sh
                if (sw <= 0 || sh <= 0) return
                const t = Math.round(Math.max(60, Math.min(700, sd ? (vizWin.fw < vizWin.fh ? vizWin.fw : vizWin.fh) : (vizWin.fh < vizWin.fw ? vizWin.fh : vizWin.fw))))
                const want = sd ? [e === "left" ? 0 : sw - t, 0, t, sh] : [0, e === "top" ? 0 : sh - t, sw, t]
                if (Math.abs(vizWin.px - want[0]) < 2 && Math.abs(vizWin.py - want[1]) < 2 && Math.abs(vizWin.fw - want[2]) < 2 && Math.abs(vizWin.fh - want[3]) < 2) return
                vizWin.px = want[0]; vizWin.py = want[1]; vizWin.fw = want[2]; vizWin.fh = want[3]
                root.saveGeom("visualizer")
            }
            VizWidget { anchors.centerIn: parent
                width: vizWin.side ? parent.height : parent.width; height: vizWin.side ? parent.width : parent.height
                rotation: !vizWin.side ? 0 : (vizWin.edge === "left" ? 90 : -90)
                running: root.on("visualizer") && Desk.awake; style: vizWin.style0; flip: vizWin.edge === "top"; pal: vizWin.pal; colorMode: vizWin.vcolor !== "" ? vizWin.vcolor : "accent"
                nBars: Number(root.optOf("visualizer", "bars", 64)); shape: root.optOf("visualizer", "shape", "square"); spacing: root.optOf("visualizer", "gap", "normal")
                gain: Number(root.optOf("visualizer", "gain", "1.4")) }
        }
    }

    // reads how bright the wallpaper is in each part of the screen, so every widget can pick dark or light text
    WallLum { path: root.wallpaper; sw: root.sw; sh: root.sh }
    // niri: the blurred wallpaper behind the workspaces in the overview (SUPER + Tab)
    NiriBackdrop { path: root.wallpaper }

    // V4.96: the widget editor (and its big side panel) is made when Edit mode starts and let go when it ends; it sat
    // in memory all the time before
    // (deskRoot, not "root: root": made by the loader, that bound EditorWindow's own root to itself, so it was empty
    // and Edit mode showed nothing)
    readonly property var deskRoot: root
    LazyLoader { active: root.editing; EditorWindow { root: deskRoot } }

    // ---- dashboard (middle of the bar edge, SUPER + W for wallpapers)
    // made when it is first opened, let go after 10 minutes closed (V4.84: it held every app's icon from the start)
    // V9.1.2: it is made a few seconds after the start and stays: opening it only shows it
    LazyPanel { id: launchP; name: "launcher-open"; ready: true; Launcher { bar: root.barRef } }
    Catch { on: launchP.item !== null && launchP.item.pre; hole: launchP.item ? launchP.item.spot : Qt.rect(0, 0, 0, 0); onHit: launchP.item.away() }
    // SUPER + Tab: every workspace with its windows; ALT + Tab: the window switcher (rice-taskview)
    TaskView { }
    // the clipboard history (SUPER + V)
    LazyPanel { name: "clip-open"; ClipboardPanel { } }
    LazyPanel { name: "walls-open"; WallPicker { } }
    // V9.00: our own animations of a new wallpaper (made for the moment it takes)
    // V9.1.2: back from the lock screen (the file is there from the start, so the first time is noticed at once too)
    Component.onCompleted: Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/.cache/rice\"; touch -a \"$HOME/.cache/rice/arrive\""])
    LazyPanel { name: "arrive"; keep: 20000; Arrive { wallpaper: root.wallpaper; onLockedNow: { Desk.away(); mainBar.hideAway() } onBack: { Desk.comeBack(); mainBar.comeBack() } } }
    LazyPanel { name: "wall-fx"; keep: 8000; WallFx { } }
    Bar { id: mainBar; nf: notifs }
    readonly property var barRef: mainBar
    // V8.10: the person in your wallpaper, cut out when the wallpaper changes (rice-depth: only once it is set up)
    Connections { target: Depth; function onCurrentChanged() { depthT.restart() } }
    Timer { id: depthT; interval: 1500; running: true; onTriggered: if (Depth.current !== "" && Depth.current !== Depth.wall) Quickshell.execDetached([root.home + "/.local/bin/rice-depth", "make"]) }
    // the bar on the left or right edge (Settings > Bar > Position)
    // V4.96: the side bar only while the bar is on the left or right (and a moment after, for its way out)
    property bool vbAlive: false
    readonly property bool vbWant: mainBar.vertical && mainBar.bc.enabled !== false
    onVbWantChanged: { if (vbWant) { vbOff.stop(); vbAlive = true } else vbOff.restart() }
    Timer { id: vbOff; interval: 2500; onTriggered: root.vbAlive = false }
    LazyLoader { active: root.vbAlive; VBar { } }
    // Settings > System > Monitors > Bar on every screen: the same bar on the other screens too
    Variants {
        model: Mon.everywhere ? Mon.others : []
        Scope { id: ob; required property var modelData; Bar { id: otherBar; scr: ob.modelData; nf: notifs } DeskCatch { bar: otherBar } }
    }
    DeskCatch { bar: mainBar }
    // V8.20: Wi-Fi, Bluetooth, sound, battery and power are cards of the bar (BarPop.qml), from a key or a script too; from
    // the dock, a side bar or with the bar off they open in a window of their own (BarMenus.qml)
    function menu(kind, o) {
        const p = o.trim().split(/\s+/), x = parseFloat(p[1]), y = p[2] || ""
        const dock = y.indexOf("dock:") === 0 ? (parseFloat(y.substring(5)) || 80) : -1
        if (dock < 0 && mainBar.takesCards) { if (menusL.item) menusL.item.open = false; mainBar.popKind(kind, x); return }
        menusL.active = true
        menusL.item.toggle(kind, x, parseFloat(y), dock)
        menusT.restart()
    }
    Trigger { name: "wifi-open"; onFired: function(o) { root.menu("wifi", o) } }
    Trigger { name: "bluetooth-open"; onFired: function(o) { root.menu("bluetooth", o) } }
    Trigger { name: "volume-open"; onFired: function(o) { root.menu("sound", o) } }
    Trigger { name: "battery-open"; onFired: function(o) { root.menu("battery", o) } }
    Trigger { name: "power-open"; onFired: function(o) { root.menu("power", o) } }
    LazyLoader { id: menusL; active: false; BarMenus { bc: mainBar.bc } }
    Timer { id: menusT; interval: 120000; repeat: true; running: menusL.active; onTriggered: if (menusL.item && !menusL.item.visible) menusL.active = false }
    // Print: the screenshot tool (the screen frozen, then Region / Window / Screen / Color), and the record menu
    LazyPanel { name: "snip-open"; Snip { } }
    // what the screenshot tool read (text, a translation, a color)
    LazyPanel { name: "snip-result"; SnipResult { } }
    // V6.55: after a screenshot: the preview card, the editor, and pictures pinned on the screen
    LazyPanel { name: "shot-card"; ShotCard { } }
    LazyPanel { name: "shot-edit"; ShotEditor { } }
    LazyPanel { name: "shot-pin"; keep: 600000; ShotPin { } }
    LazyPanel { name: "theme-wave"; keep: 20000; ThemeWave { } }
    LazyPanel { name: "rec-card"; RecCard { } }
    // SUPER + /: every key on one sheet
    LazyPanel { name: "keys-open"; Cheatsheet { } }
    // SUPER + .: every emoji by kind
    LazyPanel { name: "emoji-open"; EmojiPanel { } }
    VolumeOsd { islandTakes: mainBar.islandVolume }
    // V9.00: numbers and keys over your games (Settings > Gaming); two small files are watched, nothing else while off
    Hud { }
    LazyPanel { id: gameP; name: "gamebar-open"; GamePanel { bar: root.barRef; gb: root.cfg.gamebar ? root.cfg.gamebar : ({}) } }
    Catch { on: gameP.item !== null && gameP.item.pre; dim: 0.28; hole: gameP.item ? gameP.item.spot : Qt.rect(0, 0, 0, 0); onHit: gameP.item.hide() }
    Notifs { id: notifs; islandTakes: mainBar.islandNotifs && notifs.shellMode }
    // made only when opened, let go two minutes after it closed (less memory from the start)
    LazyPanel { id: ccP; name: "cc-open"; ready: true; ControlCenter { nf: notifs } }
    Catch { on: ccP.item !== null && ccP.item.pre; dim: ccP.item && ccP.item.edit ? 0.45 : 0; hole: ccP.item ? Qt.rect(ccP.item.sw - ccP.item.implicitWidth, 0, ccP.item.implicitWidth, 9999) : Qt.rect(0, 0, 0, 0); onHit: ccP.item.away() }

    Dock { id: dockObj; dc: root.cfg.dock ? root.cfg.dock : ({}); ic: root.iconCfg; desk: root; editing: root.editing }


}
