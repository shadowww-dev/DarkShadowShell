import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

// Edit mode (SUPER + ALT + W, the desktop's menu). V8.10: the desktop steps back into a picture of itself, and beside it is
// what you can change. Desktop: drag the widgets, pull a corner, the clock has its own panel (InspectClock.qml). Lock
// screen: the same for its clock, the music and your name (InspectLock.qml). Dock: the screen comes back to its full size,
// so you see the real dock change. Cancel puts everything back as it was, Done keeps it.
PanelWindow {
    screen: Mon.widgetScreen
    id: ed
    property var root
    property string sel: ""
    readonly property var cat: root ? root.allWidgets : []
    // V4.93: a widget of a family (Music, Weather, System, Date) shows the family's styles
    readonly property var selInfo: root && sel !== "" ? root.infoOf(sel) : null
    readonly property var selWin: sel !== "" && root && root.wins[sel] ? root.wins[sel] : null
    // ---------- desktop | lock | dock ----------
    property string mode: "desktop"
    function go(m) {
        if (m === mode) return
        sel = ""; part = m === "lock" ? "clock" : ""; mode = m
        if (m === "lock") lockIn.restart()
        if (m === "dock") root.editSec = "dock"
        keys.forceActiveFocus()
    }
    // ---------- the picture: 0 the whole screen .. 1 in its frame ----------
    property bool ready: false                // the wallpaper and the bar's picture are there
    property bool leaving: false
    property real pv: ready && !leaving && mode !== "dock" ? 1 : 0
    Behavior on pv { NumberAnimation { duration: 560; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    onPvChanged: if (leaving && pv < 0.002) root.finishEditing()
    readonly property int sideW: 360
    readonly property real k1: Math.min((width - sideW - 28 * 3) / Math.max(1, root ? root.sw : 1920), (height - 84 - 100) / Math.max(1, root ? root.sh : 1080))
    readonly property real k: 1 - (1 - k1) * pv
    readonly property real ox: pv * (28 + (width - sideW - 84 - (root ? root.sw : 1920) * k1) / 2)
    readonly property real oy: pv * (84 + (height - 184 - (root ? root.sh : 1080) * k1) / 2)
    readonly property bool solid: pv > 0.001
    function leave() { if (leaving) return; if (pv < 0.002) { root.finishEditing(); return } sel = ""; leaving = true; leaveT.start() }
    Timer { id: leaveT; interval: 900; onTriggered: ed.root.finishEditing() }
    // Cancel: the first look again, and the lock screen as it was
    property string first: ""
    function cancel() {
        settleT.stop()
        if (first !== "" && look() !== first) put(first)
        for (const k in lockWas) if (lockCfg[k] !== lockWas[k]) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-lock", "set", k, String(lockWas[k] === true ? "on" : lockWas[k] === false ? "off" : lockWas[k])])
        leave()
    }
    // the bar as it looks now (it lies under this window)
    readonly property string barPic: Quickshell.env("HOME") + "/.cache/rice/edit-bar.ppm"
    readonly property var barRef: root ? root.barRef : null
    readonly property bool barShown: !!barRef && barRef.on && !barRef.hideOn
    readonly property int barPart: barShown ? barRef.barH + barRef.gap * 2 + (barRef.flow ? barRef.flowR : 0) : 0
    Process {
        id: shotP
        running: true
        command: ["bash", "-c", "grim -l 1 -t ppm -o \"$1\" \"$2.tmp\" && mv \"$2.tmp\" \"$2\"", "_", ed.screen ? ed.screen.name : "", ed.barPic]
        onExited: { barImg.source = ""; barImg.source = "file://" + ed.barPic; readyT.restart() }
    }
    Timer { id: readyT; interval: 60; onTriggered: if (wallImg.status === Image.Loading) restart(); else ed.ready = true }
    Timer { interval: 1500; running: true; onTriggered: ed.ready = true }

    // ---------- the lock screen ----------
    property var lockCfg: ({})
    property var lockWas: ({})
    property int lockRev: 0
    property string part: ""                  // clock | side | user | back
    property bool depthBusy: false
    readonly property var lockKeys: ["depth", "d_look", "d_stack", "d_size", "d_tall", "d_x", "d_y", "d_color", "d_dim", "d_side", "media", "notifications", "avatar", "power", "greeting", "date", "style"]
    Process { id: lockP; running: true; command: [Quickshell.env("HOME") + "/.local/bin/rice-lock", "state"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text), w = {}; ed.lockKeys.forEach(function(k) { w[k] = j[k] }); ed.lockWas = w; ed.lockCfg = j; ed.lockRev++ } catch (e) { } } } }
    property var napps: []
    Process { running: true; command: [Quickshell.env("HOME") + "/.local/bin/rice-lock", "notif-apps"]
        stdout: StdioCollector { onStreamFinished: { try { ed.napps = JSON.parse(text) } catch (e) { } if (ed.napps.length === 0) ed.napps = [{ app: "Discord", n: 2, icon: "" }, { app: "Telegram", n: 1, icon: "" }] } } }
    function lget(k, d) { return lockCfg[k] !== undefined ? lockCfg[k] : d }
    function lset(k, v, live) {
        const c = Object.assign({}, lockCfg); c[k] = v; lockCfg = c; lockRev++
        if (!live) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-lock", "set", k, v === true ? "on" : v === false ? "off" : String(v)])
        // what you change is what you see when it locks
        if (!live && k !== "style" && lockCfg.style !== "depth") lset("style", "depth", false)
    }
    readonly property var clockNames: ({ style: "d_look", size: "d_size", tall: "d_tall", stack: "d_stack", tint: "d_color", depth: "depth" })
    function clockGet(k, d) {
        if (mode === "lock") { const v = lget(clockNames[k], d); return k === "style" && v === "line" ? "pen" : v }
        if (k === "style") return root.styleOf("clock")
        if (k === "size") return selWin ? selWin.sc : 1
        const c = root.cfg.clock || {}
        return c[k] !== undefined ? c[k] : d
    }
    function clockSet(k, v, live) {
        if (mode === "lock") {
            if (k === "auto") { lset("d_x", -1, false); lset("d_y", -1, false); return }
            lset(clockNames[k], k === "style" && v === "pen" ? "line" : v, live); return
        }
        const w = selWin
        if (k === "auto") {
            if (!w || !Depth.on) return
            // as big as it is now, smaller only when it would not fit beside the person
            const o = []; for (let i = 0; i < 4; i++) o.push({ x: i * 0.26, y: 0.17, w: 0.21, h: 0.83 })
            const s = Depth.place(w.dispW / root.sw, w.dispH / root.sh, root.cfg.clock && root.cfg.clock.stack === true ? [{ x: 0, y: 0.1, w: 1, h: 0.42 }, { x: 0, y: 0.56, w: 1, h: 0.42 }] : o, root.sw, root.sh)
            w.sc = Math.max(0.4, w.sc * s.f); w.px = Math.round(s.x * root.sw - w.dispW / 2); w.py = Math.round(s.y * root.sh - w.dispH / 2)
            root.saveGeom("clock"); return
        }
        if (k === "style") { root.setStyle("clock", v); return }
        if (k === "size") {
            if (!w) return
            const cx = w.px + w.dispW / 2, cy = w.py + w.dispH / 2
            w.dragging = live; w.sc = v
            w.px = Math.max(0, Math.min(root.sw - w.dispW, cx - w.dispW / 2)); w.py = Math.max(0, Math.min(root.sh - w.dispH, cy - w.dispH / 2))
            if (!live) root.saveGeom("clock")
            return
        }
        const o = {}; o[k] = v; root.patch("clock", o)
        if (!live) root.wset("clock", k, v === true ? "on" : v === false ? "off" : v)
    }
    readonly property bool clockPull: !!root && ["pen", "bubble", "glass", "fine", "rail", "beads"].indexOf(root.styleOf("clock")) >= 0
    property var now: new Date()
    Timer { interval: 5000; running: ed.visible; repeat: true; onTriggered: ed.now = new Date() }
    function two(n) { return n < 10 ? "0" + n : "" + n }

    // the dock on the right edge stays in sight next to the panel
    readonly property real topRoom: mode === "dock" && barRef && !barRef.atBottom ? barPart : 0
    readonly property real rightRoom: mode === "dock" && root && root.dockRef && root.dockRef.on && root.dockRef.edge === "right" ? root.dockRef.thick + 24 : 0
    NPal { id: pal; theme: "shell"; alpha: 1 }
    readonly property var epal: pal

    visible: root ? root.editing : false
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-widget-editor"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onVisibleChanged: { if (visible) { sel = ""; keys.forceActiveFocus() } }
    // Edit mode on one of its tabs (desktop-set edit on dock, the dock's menu ...)
    function byTab(t) { if (t === "dock" || t === "dock-add" || t === "icons") mode = "dock"; else if (t === "lock") go("lock") }
    Connections { target: ed.root; function onEditSecChanged() { ed.byTab(ed.root.editSec) } }

    // the widgets themselves: one window with everything in it, so a frame of dragging is one surface to draw.
    // They move in once this window is on the screen (else they would be gone for a moment)
    Rectangle { anchors.fill: parent; visible: ed.solid; color: Qt.darker(pal.surface, 1.25)
        // a soft light in your color behind the picture
        Blob { x: -width * 0.3; y: parent.height - height * 0.6; width: parent.height * 1.1; height: width; kind: Look.shape; color: pal.container; opacity: 0.25 * ed.pv; visible: !Look.sq } }
    Item {
        id: stage
        x: ed.ox; y: ed.oy; width: ed.root ? ed.root.sw : ed.width; height: ed.root ? ed.root.sh : ed.height
        transformOrigin: Item.TopLeft; scale: ed.k
        Image {
            id: wallImg
            anchors.fill: parent; visible: ed.solid
            source: ed.root && ed.root.wallpaper !== "" && !/\.(mp4|webm|mkv|mov|avi|m4v)$/i.test(ed.root.wallpaper) ? "file://" + ed.root.wallpaper : ""
            sourceSize.width: ed.root ? ed.root.sw : 1920; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true
        }
        Image { id: softImg; visible: false; width: 480; height: Math.round(480 * stage.height / Math.max(1, stage.width)); source: wallImg.source; sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; asynchronous: true }
        MultiEffect { id: softWall; visible: false; width: softImg.width; height: softImg.height; source: softImg; autoPaddingEnabled: false; blurEnabled: true; blurMax: 32; blur: 0.8; saturation: 0.2; layer.enabled: true }
        Binding { target: Look; property: "editSoft"; value: softImg.status === Image.Ready && Look.blur && !Look.flat ? softWall : null }
        Binding { target: Look; property: "editSoftK"; value: 480 / Math.max(1, stage.width) }
        // the desktop, or the lock screen in its place
        Item {
            id: desk
            anchors.fill: parent
            opacity: ed.mode === "lock" ? 0 : 1; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 320 } }
            Item { visible: ed.solid && ed.barPart > 0; clip: true; width: parent.width; height: ed.barPart; y: ed.barRef && ed.barRef.atBottom ? parent.height - height : 0
                Image { id: barImg; cache: false; asynchronous: true; mipmap: true; width: stage.width; height: stage.height; y: ed.barRef && ed.barRef.atBottom ? parent.height - stage.height : 0 } }
            Item { id: host; anchors.fill: parent; enabled: false }
            // ---------- one frame per widget on the desktop ----------
            Repeater {
                model: ed.root && ed.mode === "desktop" ? ed.root.allWidgets : []
                delegate: Item {
                    id: fr
                    readonly property var w: ed.root.wins[modelData.id] || null
                    readonly property bool on: ed.root.enabledOf(modelData.id) && w !== null
                    readonly property bool picked: ed.sel === modelData.id
                    visible: on
                    x: w ? w.px : 0
                    y: w ? w.py : 0
                    width: w ? w.dispW : 0
                    height: w ? w.dispH : 0
                    z: picked ? 5 : 1

                    // the outline
                    Rectangle {
                        anchors.fill: parent; anchors.margins: -5
                        radius: Look.sq ? 0 : 18
                        color: fr.picked ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                        border.width: (fr.picked ? 2 : 1) / ed.k
                        border.color: Qt.rgba(1, 1, 1, fr.picked ? 0.9 : (body.containsMouse ? 0.55 : 0.2))
                        Behavior on border.color { ColorAnimation { duration: 120 } }
                    }
                    // name tag
                    Rectangle {
                        visible: !fr.picked
                        x: 8; y: 8
                        transformOrigin: Item.TopLeft; scale: 1 / ed.k
                        width: tagT.implicitWidth + 14; height: 20; radius: Look.sq ? 0 : (10)
                        color: Qt.rgba(0.05, 0.05, 0.06, 0.75)
                        T { id: tagT; anchors.centerIn: parent; text: Tr.t(modelData.name); font.pixelSize: 10; color: "#d0d0d4" }
                    }

                    // move
                    MouseArea {
                        id: body
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real sx: 0
                        property real sy: 0
                        property real ox: 0
                        property real oy: 0
                        property bool moved: false
                        onPressed: function(m) {
                            moved = false
                            Sfx.play("select")
                            ed.sel = modelData.id
                            keys.forceActiveFocus()
                            const g = mapToItem(stage, m.x, m.y)
                            sx = g.x; sy = g.y; ox = fr.w.px; oy = fr.w.py
                            ed.gather(modelData.id)
                            fr.w.dragging = true
                        }
                        onPositionChanged: function(m) {
                            if (!pressed) return
                            const g = mapToItem(stage, m.x, m.y)
                            if (!moved && Math.abs(g.x - sx) + Math.abs(g.y - sy) < 3) return
                            moved = true
                            const rx = ox + g.x - sx, ry = oy + g.y - sy, W = fr.w.dispW, H = fr.w.dispH
                            let nx, ny
                            if (m.modifiers & Qt.AltModifier) {
                                ed.gv = null; ed.gh = null
                                nx = Math.max(0, Math.min(ed.root.sw - W, rx)); ny = Math.max(0, Math.min(ed.root.sh - H, ry))
                            } else { nx = ed.snapTo(rx, W, ed.root.sw, ry, H, true); ny = ed.snapTo(ry, H, ed.root.sh, nx, W, false) }
                            fr.w.px = nx
                            fr.w.py = ny
                        }
                        onReleased: {
                            ed.gv = null; ed.gh = null
                            fr.w.px = Math.round(fr.w.px); fr.w.py = Math.round(fr.w.py)
                            fr.w.dragging = false
                            if (moved) ed.root.saveGeom(modelData.id)
                        }
                    }

                    // resize handles: corners (and edges for free-size widgets)
                    Repeater {
                        // (V9.1.3: the clock with drawn digits is pulled up and down by its edges: taller, not bigger)
                        model: fr.picked ? (modelData.free ? ["tl", "tr", "bl", "br", "t", "b", "l", "r"] : fr.pull ? ["tl", "tr", "bl", "br", "t", "b"] : ["tl", "tr", "bl", "br"]) : []
                        delegate: Rectangle {
                            readonly property string h: modelData
                            readonly property bool corner: h.length === 2
                            readonly property bool grip: fr.pull && !corner
                            width: corner ? 14 : grip ? 58 : (h === "t" || h === "b" ? 26 : 8)
                            height: corner ? 14 : grip ? 16 : (h === "t" || h === "b" ? 8 : 26)
                            radius: Look.sq ? 0 : (corner ? 7 : height / 2)
                            color: grip ? pal.primary : "#F6F5F4"
                            Rectangle { visible: parent.grip; anchors.centerIn: parent; width: 22; height: 3; radius: 1.5; color: pal.inkPrimary }
                            border.width: 2
                            border.color: "#101012"
                            x: (h.indexOf("l") >= 0 ? 0 : (h.indexOf("r") >= 0 ? fr.width : fr.width / 2)) - width / 2
                            y: (h.indexOf("t") >= 0 ? 0 : (h.indexOf("b") >= 0 ? fr.height : fr.height / 2)) - height / 2 - (grip && h === "t" ? 12 / ed.k : 0)       // (the date stays readable)
                            scale: (hm.containsMouse || hm.pressed ? 1.25 : 1) / ed.k
                            Behavior on scale { NumberAnimation { duration: 100 } }
                            MouseArea {
                                id: hm
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: parent.h === "tl" || parent.h === "br" ? Qt.SizeFDiagCursor
                                           : parent.h === "tr" || parent.h === "bl" ? Qt.SizeBDiagCursor
                                           : parent.h === "t" || parent.h === "b" ? Qt.SizeVerCursor : Qt.SizeHorCursor
                                property real l0: 0
                                property real t0: 0
                                property real r0: 0
                                property real b0: 0
                                onPressed: {
                                    Sfx.play("select")
                                    const w = fr.w
                                    l0 = w.px; t0 = w.py; r0 = w.px + w.dispW; b0 = w.py + w.dispH
                                    w.dragging = true
                                    tall0 = ed.root.cfg.clock && ed.root.cfg.clock.tall !== undefined ? Number(ed.root.cfg.clock.tall) : 2
                                }
                                property real tall0: 2
                                onPositionChanged: function(m) {
                                    if (!pressed) return
                                    const w = fr.w, h = parent.h
                                    const g = mapToItem(stage, m.x, m.y)
                                    const SW = ed.root.sw, SH = ed.root.sh
                                    if (parent.grip) {
                                        // the other edge stays; the date over the digits keeps its size
                                        const top = h === "t", d = 44 * w.sc
                                        const want = top ? b0 - Math.max(0, g.y) : Math.min(SH, g.y) - t0
                                        const most = ((top ? b0 : SH - t0) - d) / Math.max(1, b0 - t0 - d) * tall0
                                        const v = Math.max(0.9, Math.min(6, most, (want - d) / Math.max(1, b0 - t0 - d) * tall0))
                                        ed.root.patch("clock", { tall: Math.round(v * 100) / 100 })
                                        if (top) w.py = Math.max(0, b0 - w.dispH)
                                    } else if (fr.modelFree) {
                                        let l = l0, t = t0, r = r0, b = b0
                                        if (h.indexOf("l") >= 0) l = Math.max(0, Math.min(r0 - 120, g.x))
                                        if (h.indexOf("r") >= 0) r = Math.min(SW, Math.max(l0 + 120, g.x))
                                        if (h.indexOf("t") >= 0) t = Math.max(0, Math.min(b0 - 40, g.y))
                                        if (h.indexOf("b") >= 0) b = Math.min(SH, Math.max(t0 + 40, g.y))
                                        w.px = l; w.py = t; w.fw = r - l; w.fh = b - t
                                    } else {
                                        // keep the opposite corner still, keep the shape
                                        const ax = h.indexOf("l") >= 0 ? r0 : l0
                                        const ay = h.indexOf("t") >= 0 ? b0 : t0
                                        let s = Math.max(Math.abs(g.x - ax) / w.cw, Math.abs(g.y - ay) / w.ch)
                                        const maxS = Math.min((h.indexOf("l") >= 0 ? ax : SW - ax) / w.cw, (h.indexOf("t") >= 0 ? ay : SH - ay) / w.ch)
                                        s = Math.max(0.4, Math.min(3, Math.min(maxS, s)))
                                        w.sc = s
                                        w.px = h.indexOf("l") >= 0 ? ax - w.cw * s : ax
                                        w.py = h.indexOf("t") >= 0 ? ay - w.ch * s : ay
                                    }
                                }
                                onReleased: {
                                    const w = fr.w
                                    w.px = Math.round(w.px); w.py = Math.round(w.py)
                                    w.fw = Math.round(w.fw); w.fh = Math.round(w.fh)
                                    w.dragging = false
                                    if (parent.grip) ed.root.wset("clock", "tall", ed.root.cfg.clock.tall)
                                    ed.root.saveGeom(fr.wid)
                                }
                            }
                        }
                    }
                    readonly property bool modelFree: modelData.free === true
                    readonly property bool pull: modelData.id === "clock" && ["pen", "bubble", "glass", "fine", "rail", "beads"].indexOf(ed.root.styleOf("clock")) >= 0
                    readonly property string wid: modelData.id
                }
            }
        }
        Loader {
            id: lockL
            anchors.fill: parent; active: ed.mode === "lock" || opacity > 0
            opacity: ed.mode === "lock" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 320 } }
            sourceComponent: LockFace {
                edit: true; pal: lpal; cfg: ed.lockCfg; wall: ed.root ? ed.root.wallpaper : ""
                cut: ed.lockCfg.depth !== false && Depth.on ? Depth.cut : ""
                hh: ed.lockCfg.clock_24h === false ? String((ed.now.getHours() + 11) % 12 + 1) : ed.two(ed.now.getHours()); mm: ed.two(ed.now.getMinutes())
                dateText: Tr.day(ed.now.getDay()) + ", " + ed.now.getDate() + " " + Tr.month(ed.now.getMonth(), true)
                weather: BarSvc.wx ? BarSvc.wx.cond + "  " + BarSvc.wx.temp + "°" : ""
                player: Player; napps: ed.napps
                user: { const n = Quickshell.env("USER") || ""; return n.charAt(0).toUpperCase() + n.slice(1) }
                faceSrc: ed.lockCfg.has_face ? "file://" + Quickshell.env("HOME") + "/.face" : ""
                t: ed.lockT
            }
        }
        NPal { id: lpal; theme: "shell"; alpha: 0.62 }
        Item { id: lockMarks; anchors.fill: parent; visible: ed.mode === "lock" && ed.lockT > 0.9 }
    }
    property real lockT: 0
    NumberAnimation { id: lockIn; target: ed; property: "lockT"; from: 0; to: 1; duration: 1500 }
    // the picture's round corners
    Repeater { model: 4
        Ear { required property int index; visible: ed.solid && !Look.sq; turn: index; r: 28 * ed.pv; fill: Qt.darker(pal.surface, 1.25)
            x: index === 1 || index === 2 ? ed.ox + stage.width * ed.k - r : ed.ox; y: index >= 2 ? ed.oy + stage.height * ed.k - r : ed.oy } }
    Timer { interval: 16; repeat: true; running: Look.editHost !== host && ed.visible; triggeredOnStart: false
        onTriggered: if (ed.backingWindowVisible) Look.editHost = host }
    Component.onDestruction: { if (Look.editHost === host) Look.editHost = null; Look.editSoft = null }

    function info(id) { for (let i = 0; i < cat.length; i++) if (cat[i].id === id) return cat[i]; return null }
    // ---------- magnets: the screen's edges and center, and the other widgets (their edges and centers, and a gap of
    // 16 px beside them). The line it caught on shows while you hold it; Alt: no magnets
    property var gv: null                  // the line that stands: { p, a, b } (its place, from, to)
    property var gh: null                  // the line that lies
    property var others: []
    function gather(id) {
        const l = []
        for (const k in root.wins) { const w = root.wins[k]; if (k !== id && w && root.enabledOf(k) && !w.free) l.push({ x: w.px, y: w.py, w: w.dispW, h: w.dispH }) }
        others = l
    }
    // one direction: v the place, size its length, c / cs the place and length in the other direction
    function snapTo(v, size, hi, c, cs, stand) {
        let best = null, d = 9
        function tryAt(nv, line, a, b) { const k = Math.abs(nv - v); if (k < d) { d = k; best = { v: nv, line: line, a: a, b: b } } }
        const far = stand ? root.sh : root.sw
        tryAt(0, null); tryAt(hi - size, null); tryAt((hi - size) / 2, hi / 2, 0, far)
        for (const o of others) {
            const p = stand ? o.x : o.y, s = stand ? o.w : o.h, q = stand ? o.y : o.x, qs = stand ? o.h : o.w
            const a = Math.min(q, c), b = Math.max(q + qs, c + cs)
            tryAt(p, p, a, b); tryAt(p + s - size, p + s, a, b); tryAt(p + s / 2 - size / 2, p + s / 2, a, b)
            tryAt(p + s, p + s, a, b); tryAt(p - size, p, a, b)
            if (q < c + cs && q + qs > c) { tryAt(p + s + 16, p + s + 8, a, b); tryAt(p - size - 16, p - 8, a, b) }
        }
        const g = best && best.line !== null ? { p: best.line, a: best.a, b: best.b } : null
        if (stand) gv = g; else gh = g
        return Math.max(0, Math.min(hi - size, best ? best.v : v))
    }

    // ---------- undo and redo: every settled look of the widgets while you edit ----------
    property var past: []
    property var future: []
    property string settled: ""
    readonly property bool canUndo: past.length > 0
    readonly property bool canRedo: future.length > 0
    // the widgets as one text: what is the default is left out, so the same look is always the same text
    function look() {
        const c = root ? root.cfg : null
        if (!c || !c.widgets) return ""
        function one(w) {
            const o = {}
            Object.keys(w || {}).sort().forEach(function(k) {
                const v = w[k]
                if (v === undefined || v === null || (k === "scale" && Number(v) === 1) || ((k === "opacity" || k === "bg") && Number(v) === 1) || (k === "flip" && v === false) || (k === "enabled" && v !== true)) return
                o[k] = v
            })
            return o
        }
        const l = { clock: one(c.clock), widgets: {} }
        Object.keys(c.widgets).sort().forEach(function(k) { const o = one(c.widgets[k]); if (Object.keys(o).length) l.widgets[k] = o })
        return JSON.stringify(l)
    }
    function settle() {
        const n = look()
        if (n === "") return
        if (settled === "") { settled = n; return }
        if (n === settled) return
        past = past.concat([settled]).slice(-40); future = []; settled = n
    }
    Timer { id: settleT; interval: 600; onTriggered: if (ed.selWin && ed.selWin.dragging) restart(); else ed.settle() }
    Connections { target: ed.root; function onCfgChanged() { settleT.restart() } }
    Component.onCompleted: { settled = look(); first = settled; byTab(root.editSec !== "" ? root.editSec : root.editTab) }
    function put(text) {
        const l = JSON.parse(text), c = JSON.parse(JSON.stringify(root.cfg))
        c.clock = Object.assign({ enabled: false }, l.clock)
        for (const k in c.widgets) c.widgets[k] = Object.assign({ enabled: false }, l.widgets[k] || {})
        settled = text
        root.cfg = c
        root.ds(["layout-put", text])
        if (sel !== "" && !root.enabledOf(sel)) sel = ""
        Sfx.play("select")
    }
    function undo() { settleT.stop(); settle(); if (!canUndo) return; const t = past[past.length - 1]; future = future.concat([settled]); past = past.slice(0, -1); put(t) }
    function redo() { settleT.stop(); settle(); if (!canRedo) return; const t = future[future.length - 1]; past = past.concat([settled]); future = future.slice(0, -1); put(t) }

    function pick(id) {
        if (!root.enabledOf(id)) root.addWidget(id)
        // a family: the widget of it that is on
        if (root.families[id]) { const m = root.memberOn(id); sel = m !== "" ? m : root.families[id][0][1] } else sel = id
        keys.forceActiveFocus()
    }
    function nudge(dx, dy) {
        const w = selWin
        if (!w) return
        w.px = Math.max(0, Math.min(root.sw - w.dispW, w.px + dx))
        w.py = Math.max(0, Math.min(root.sh - w.dispH, w.py + dy))
        root.saveGeom(sel)
    }

    // ---------- keyboard ----------
    Item {
        id: keys
        focus: true
        Keys.onPressed: function(e) {
            const step = (e.modifiers & Qt.ShiftModifier) ? 10 : 1
            if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Z) { if (e.modifiers & Qt.ShiftModifier) ed.redo(); else ed.undo(); e.accepted = true }
            else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Y) { ed.redo(); e.accepted = true }
            else if (e.key === Qt.Key_Escape) { if (ed.sel !== "") ed.sel = ""; else if (ed.part !== "" && ed.mode === "lock" && ed.part !== "clock") ed.part = "clock"; else ed.leave(); e.accepted = true }
            else if ((e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) && ed.sel !== "") { root.removeWidget(ed.sel); ed.sel = ""; e.accepted = true }
            else if (e.key === Qt.Key_Left) { ed.nudge(-step, 0); e.accepted = true }
            else if (e.key === Qt.Key_Right) { ed.nudge(step, 0); e.accepted = true }
            else if (e.key === Qt.Key_Up) { ed.nudge(0, -step); e.accepted = true }
            else if (e.key === Qt.Key_Down) { ed.nudge(0, step); e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { ed.leave(); e.accepted = true }
        }
    }

    // click on empty space: nothing selected
    MouseArea {
        anchors.fill: parent; z: -1
        onClicked: { ed.sel = ""; if (ed.mode === "lock") ed.part = "back"; keys.forceActiveFocus() }
    }

    // the line a widget caught on
    Rectangle { parent: stage; visible: ed.gv !== null; z: 8; x: ed.gv ? Math.round(ed.gv.p) : 0; y: ed.gv ? ed.gv.a - 12 : 0; width: 1.5 / ed.k; height: ed.gv ? ed.gv.b - ed.gv.a + 24 : 0; color: Look.accentHi }
    Rectangle { parent: stage; visible: ed.gh !== null; z: 8; y: ed.gh ? Math.round(ed.gh.p) : 0; x: ed.gh ? ed.gh.a - 12 : 0; height: 1.5 / ed.k; width: ed.gh ? ed.gh.b - ed.gh.a + 24 : 0; color: Look.accentHi }

    // ---------- toolbar under the selected widget ----------
    Column {
        id: tb
        visible: ed.selWin !== null && ed.mode === "desktop" && ed.root.enabledOf(ed.sel) && !ed.leaving
        spacing: 8
        z: 20
        readonly property real fx: ed.selWin ? ed.ox + ed.selWin.px * ed.k : 0
        readonly property real fy: ed.selWin ? ed.oy + ed.selWin.py * ed.k : 0
        readonly property real fw: ed.selWin ? ed.selWin.dispW * ed.k : 0
        readonly property real fh: ed.selWin ? ed.selWin.dispH * ed.k : 0
        readonly property bool below: fy + fh + 16 + height < ed.height - 96
        x: Math.max(12, Math.min(ed.width - ed.sideW - 50 - width, fx + fw / 2 - width / 2))
        y: below ? fy + fh + 16 : Math.max(12, fy - height - 16)
        Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            EdChip { text: Math.round(tb.fw / ed.k) + "x" + Math.round(tb.fh / ed.k) }
            EdChip { text: (tb.fh > 0 ? (tb.fw / tb.fh).toFixed(2) : "1") + ":1" }
            EdChip { visible: ed.selInfo && !ed.selInfo.free; text: Math.round((ed.selWin ? ed.selWin.sc : 1) * 100) + "%" }
            EdIcon {
                icon: ""
                tip: ed.selInfo && ed.selInfo.free ? Tr.t("Full width") : Tr.t("Actual size")
                onClicked: {
                    const w = ed.selWin
                    if (ed.selInfo.free) { w.px = 0; w.fw = ed.root.sw }
                    else { const cx = w.px + w.dispW / 2, cy = w.py + w.dispH / 2; w.sc = 1
                           w.px = Math.max(0, Math.min(ed.root.sw - w.cw, cx - w.cw / 2)); w.py = Math.max(0, Math.min(ed.root.sh - w.ch, cy - w.ch / 2)) }
                    ed.root.saveGeom(ed.sel)
                }
            }
            EdIcon {
                icon: ed.selInfo && ed.selInfo.free ? "" : ""
                tip: ed.selInfo && ed.selInfo.free ? Tr.t("Flip") : Tr.t("Center on screen")
                active: ed.selInfo && ed.selInfo.free ? (ed.selWin ? ed.selWin.flp : false) : false
                onClicked: {
                    const w = ed.selWin
                    if (ed.selInfo.free) { w.flp = !w.flp; ed.root.wset(ed.sel, "flip", w.flp ? "on" : "off") }
                    else { w.px = Math.round((ed.root.sw - w.dispW) / 2); w.py = Math.round((ed.root.sh - w.dispH) / 2); ed.root.saveGeom(ed.sel) }
                }
            }
            EdIcon { icon: ""; tip: Tr.t("Reset"); onClicked: ed.root.resetWidget(ed.sel) }
            EdIcon { icon: ""; tip: Tr.t("Remove"); danger: true; onClicked: { ed.root.removeWidget(ed.sel); ed.sel = "" } }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            EdDrop {
                up: !tb.below
                visible: ed.selInfo && ed.selInfo.styles !== undefined && ed.sel !== "clock"
                options: ed.selInfo && ed.selInfo.styles ? ed.selInfo.styles : []
                current: ed.root.styleOf(ed.sel)
                onChosen: function(v) { const n = ed.root.setStyle(ed.sel, v); if (n && n !== ed.sel) ed.sel = n }
            }
            EdDrop {
                up: !tb.below
                visible: ed.selInfo && ed.selInfo.opts !== undefined && !(ed.sel === "clock" && icl.isDrawn)
                options: ed.selInfo && ed.selInfo.opts ? ed.selInfo.opts : []
                current: ed.selInfo && ed.selInfo.opts ? ed.root.optOf(ed.sel, ed.selInfo.optKey, ed.selInfo.optDefault) : ""
                onChosen: function(v) { ed.root.setOpt(ed.sel, ed.selInfo.optKey, v) }
            }
            EdSlider {
                icon: ""
                tip: Tr.t("Opacity")
                value: ed.selWin ? ed.selWin.op : 1
                from: 0.1
                onMoved: function(v) { if (ed.selWin) ed.selWin.op = v }
                onDone: function(v) { ed.root.wset(ed.sel, "opacity", v.toFixed(2)) }
            }
            EdSlider {
                visible: ed.selInfo && ed.selInfo.card === true
                icon: ""
                tip: Tr.t("Background")
                value: ed.selWin ? ed.selWin.bgv : 1
                from: 0
                onMoved: function(v) { if (ed.selWin) ed.selWin.bgv = v }
                onDone: function(v) { ed.root.wset(ed.sel, "bg", v.toFixed(2)) }
            }
        }
    }

    // ---------- the lock screen's parts: click one, the clock moves and stretches ----------
    component Mark: Item {
        id: mk
        parent: lockMarks
        property string key: ""
        property Item of: null
        readonly property bool on: ed.part === key
        property bool hot: false
        visible: of !== null
        x: of ? of.x - 12 : 0; y: of ? of.y - 12 : 0; width: of ? of.width + 24 : 0; height: of ? of.height + 24 : 0
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : 26; color: "transparent"; border.width: (mk.on ? 2 : 1) / ed.k; border.color: mk.on ? pal.primary : Qt.rgba(1, 1, 1, mk.hot ? 0.6 : 0.22); Behavior on border.color { ColorAnimation { duration: 140 } } }
    }
    Mark {
        id: mkC
        key: "clock"; of: lockL.item ? lockL.item.clockItem : null
        hot: cma.containsMouse
        MouseArea {
            id: cma
            anchors.fill: parent; hoverEnabled: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real gx: 0
            property real gy: 0
            property bool moved: false
            function to(m, live) {
                const q = mapToItem(stage, m.x, m.y), c = mkC.of, W = stage.width, H = stage.height
                let x = q.x - gx + c.width / 2, y = q.y - gy + c.height / 2
                if (!(m.modifiers & Qt.AltModifier) && Math.abs(x - W / 2) < 14) { x = W / 2; ed.gv = { p: W / 2, a: 0, b: H } } else ed.gv = null
                ed.lset("d_x", Math.round(Math.max(0, Math.min(1, x / W)) * 1000) / 1000, live); ed.lset("d_y", Math.round(Math.max(0, Math.min(1, y / H)) * 1000) / 1000, live)
            }
            onPressed: function(m) { ed.part = "clock"; moved = false; Sfx.play("select"); const q = mapToItem(stage, m.x, m.y); gx = q.x - mkC.of.x; gy = q.y - mkC.of.y; keys.forceActiveFocus() }
            onPositionChanged: function(m) { if (!pressed) return; if (!moved) { // where it stands now, at the size it has now
                    moved = true; ed.lset("d_size", Math.round((ed.lget("d_stack", false) ? mkC.of.height / 2.13 : mkC.of.height) / stage.height * 1000) / 1000, true) }
                to(m, true) }
            onReleased: function(m) { ed.gv = null; if (moved) { ed.lset("d_size", ed.lget("d_size", 0.32), false); to(m, false) } }
        }
        // the corner: bigger; the lower edge: taller
        Repeater { model: ["b", "br"]
            delegate: Rectangle {
                id: hd
                required property string modelData
                visible: mkC.on
                width: modelData === "b" ? 34 : 16; height: modelData === "b" ? 10 : 16; radius: Look.sq ? 0 : height / 2; color: "#F6F5F4"; border.width: 2; border.color: "#101012"
                x: (modelData === "b" ? mkC.width / 2 : mkC.width) - width / 2; y: mkC.height - height / 2
                scale: (hdm.containsMouse || hdm.pressed ? 1.25 : 1) / ed.k
                MouseArea {
                    id: hdm
                    anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; preventStealing: true; cursorShape: hd.modelData === "b" ? Qt.SizeVerCursor : Qt.SizeFDiagCursor
                    property real h0: 1
                    property real y0: 0
                    property real top0: 0
                    property real cx0: 0
                    property real s0: 0.3
                    property real t0: 2
                    onPressed: function(m) { const c = mkC.of; h0 = c.height; top0 = c.y; cx0 = c.x + c.width / 2; y0 = mapToItem(stage, m.x, m.y).y; s0 = (ed.lget("d_stack", false) ? c.height / 2.13 : c.height) / stage.height; t0 = ed.lget("d_tall", 2) }
                    function to(m, live) {
                        const f = Math.max(0.2, (h0 + mapToItem(stage, m.x, m.y).y - y0) / h0)
                        let s = s0 * f, t = t0
                        if (hd.modelData === "b") { t = Math.max(0.9, Math.min(3.6, t0 * f)); s = s0 * t / t0 }
                        s = Math.max(0.1, Math.min(0.8, s))
                        ed.lset("d_size", Math.round(s * 1000) / 1000, live); if (hd.modelData === "b") ed.lset("d_tall", Math.round(t * 100) / 100, live)
                        // the upper edge stays where it is
                        ed.lset("d_x", Math.round(cx0 / stage.width * 1000) / 1000, live); ed.lset("d_y", Math.round((top0 + h0 * s / s0 / 2) / stage.height * 1000) / 1000, live)
                    }
                    onPositionChanged: function(m) { if (pressed) to(m, true) }
                    onReleased: function(m) { to(m, false) }
                }
            } }
    }
    Mark { key: "side"; of: lockL.item ? lockL.item.sideItem : null; hot: sma.containsMouse; visible: of !== null && of.height > 10
        MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); ed.part = "side"; keys.forceActiveFocus() } } }
    Mark { key: "user"; of: lockL.item ? lockL.item.userItem : null; hot: uma.containsMouse
        MouseArea { id: uma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); ed.part = "user"; keys.forceActiveFocus() } } }

    // ---------- around the picture ----------
    readonly property real show: ready && !leaving ? 1 : 0
    property real ui: show
    Behavior on ui { NumberAnimation { duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }

    // the title, and Cancel / Done
    Text {
        x: 32; y: 20 - (1 - ed.ui) * 30; opacity: ed.ui * (ed.mode === "dock" ? 0 : 1)
        text: ed.mode === "lock" ? Tr.t("Lock screen") : Tr.t("Desktop"); color: pal.fg; font.family: Fonts.main; font.pixelSize: 26; font.weight: Font.Bold
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }
    Text {
        x: 34; y: 58 - (1 - ed.ui) * 30; width: ed.width - 520; elide: Text.ElideRight; opacity: ed.ui * (ed.mode === "dock" ? 0 : 1)
        text: ed.mode === "lock" ? Tr.t("Click a part to change it  ·  drag the clock, its lower edge stretches it") : ed.sel === "clock" && ed.clockPull ? Tr.t("Pull the upper or lower edge of the clock: it gets taller  ·  a corner makes it bigger") : Tr.t("Drag to move, pull a corner  ·  arrows nudge  ·  Ctrl+Z undoes  ·  Alt: no magnets"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 12
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 28 + ed.rightRoom; y: 22 + ed.topRoom - (1 - ed.ui) * 30; opacity: ed.ui; spacing: 8; z: 31
        layoutDirection: Qt.RightToLeft
        Repeater {
            model: [["done", "check", Tr.t("Done")], ["cancel", "close", Tr.t("Cancel")], ["redo", "redo", ""], ["undo", "undo", ""]]
            delegate: Rectangle {
                id: hb
                required property var modelData
                readonly property bool main: modelData[0] === "done"
                readonly property bool can: modelData[0] === "undo" ? ed.canUndo : modelData[0] === "redo" ? ed.canRedo : true
                visible: modelData[2] !== "" || ed.mode === "desktop"
                width: modelData[2] === "" ? 46 : hr.implicitWidth + 40; height: 46; radius: Look.sq ? 0 : (hbm.pressed ? 14 : 23)
                color: main ? pal.primary : (hbm.containsMouse && can ? pal.cardHi : pal.card); opacity: can ? 1 : 0.4
                Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                Row { id: hr; anchors.centerIn: parent; spacing: 7
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 19; name: hb.modelData[1]; glyph: ""; color: hb.main ? pal.inkPrimary : pal.fg }
                    Text { visible: hb.modelData[2] !== ""; anchors.verticalCenter: parent.verticalCenter; text: hb.modelData[2]; color: hb.main ? pal.inkPrimary : pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold } }
                MouseArea { id: hbm; anchors.fill: parent; hoverEnabled: true; cursorShape: hb.can ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: { const a = hb.modelData[0]; if (a === "done") { settleT.stop(); ed.leave() } else if (a === "cancel") ed.cancel(); else if (a === "undo") ed.undo(); else ed.redo() } }
            }
        }
    }
    // Desktop | Lock screen | Dock
    Rectangle {
        id: sw
        z: 31
        x: Math.round(ed.mode === "dock" ? 32 : ed.ox + (stage.width * ed.k - width) / 2); y: ed.mode === "dock" ? 22 + ed.topRoom : ed.height - 74 + (1 - ed.ui) * 40; opacity: ed.ui
        Behavior on x { enabled: ed.ui > 0.98; NumberAnimation { duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        Behavior on y { enabled: ed.ui > 0.98; NumberAnimation { duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        width: swr.width + 12; height: 54; radius: Look.sq ? 0 : 27; color: pal.card
        readonly property var modes: [["desktop", "desktop_windows", Tr.t("Desktop")], ["lock", "lock", Tr.t("Lock screen")], ["dock", "dock_to_bottom", Tr.t("Dock and icons")]]
        property Item cur: null
        Rectangle { visible: sw.cur !== null; x: 6 + (sw.cur ? sw.cur.x : 0); y: 6; width: sw.cur ? sw.cur.width : 0; height: 42; radius: Look.sq ? 0 : 21; color: pal.primary
            Behavior on x { NumberAnimation { duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } } Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } } }
        Row { id: swr; x: 6; y: 6
            Repeater { model: sw.modes
                delegate: Item { id: sg; required property var modelData; readonly property bool on: ed.mode === modelData[0]
                    width: sgr.implicitWidth + 36; height: 42
                    onOnChanged: if (on) sw.cur = sg
                    Component.onCompleted: if (on) sw.cur = sg
                    Row { id: sgr; anchors.centerIn: parent; spacing: 8
                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: sg.modelData[1]; glyph: ""; color: sg.on ? pal.inkPrimary : pal.fg }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: sg.modelData[2]; color: sg.on ? pal.inkPrimary : pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); ed.go(sg.modelData[0]) } } } } }
    }
    // the side: the widgets (or the dock), the clock, the lock screen's parts
    readonly property bool clockPanel: (mode === "desktop" && sel === "clock") || (mode === "lock" && part === "clock")
    EditPanel {
        id: panel
        ed: ed
        mode: ed.mode
        width: ed.sideW
        x: ed.width - width - 28 - ed.rightRoom; y: 84 + ed.topRoom
        maxH: ed.height - y - 28
        shown: ed.ready && !ed.leaving && ed.mode !== "lock" && !ed.clockPanel
        z: 30
    }
    Rectangle {
        id: ins
        z: 30
        readonly property bool shown: ed.ready && !ed.leaving && (ed.mode === "lock" || ed.clockPanel)
        property real p: shown ? 1 : 0
        Behavior on p { NumberAnimation { duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        visible: p > 0.01; opacity: p
        x: ed.width - width - 28 + 60 * (1 - p); y: 84; width: ed.sideW; height: Math.min(ed.height - 112, insF.contentHeight + 36); radius: Look.sq ? 0 : 30; color: pal.surface; border.width: 1; border.color: pal.line
        Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        Frame { visible: Look.sq && Look.frameIn > 0 }
        MouseArea { anchors.fill: parent }
        Flickable {
            SmoothWheel { flick: insF }
            id: insF
            anchors.fill: parent; anchors.margins: 18; clip: true; boundsBehavior: Flickable.StopAtBounds
            contentHeight: ed.clockPanel || (ed.mode !== "lock") ? icl.implicitHeight : ilk.implicitHeight
            InspectClock {
                id: icl
                width: parent.width; visible: ed.clockPanel || ed.mode !== "lock"
                pal: epal; lock: ed.mode === "lock"; hh: ed.two(ed.now.getHours()); mm: ed.two(ed.now.getMinutes())
                rev: ed.lockRev + (ed.root && ed.root.cfgText ? 0 : 0)
                get: ed.clockGet; set: ed.clockSet
            }
            InspectLock {
                id: ilk
                width: parent.width; visible: ed.mode === "lock" && !ed.clockPanel
                pal: epal; part: ed.part === "" ? "back" : ed.part; rev: ed.lockRev; get: ed.lget; set: ed.lset; busy: ed.depthBusy
                onSetup: { ed.depthBusy = true; depthP.running = true }
            }
        }
    }
    Connections { target: ed.root; function onCfgChanged() { ed.lockRev++ } }
    Process { id: depthP; command: [Quickshell.env("HOME") + "/.local/bin/rice-depth", "setup"]; onExited: ed.depthBusy = false }

    // ---------- small parts ----------
    component EdChip: Rectangle {
        property string text: ""
        height: 30
        width: ct.implicitWidth + 18
        radius: Look.sq ? 0 : (15)
        color: pal.surface
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        T { id: ct; anchors.centerIn: parent; text: parent.text; font.pixelSize: 11; color: "#e8e8ec" }
    }
    component EdIcon: Rectangle {
        id: ei
        property string icon: ""
        property string tip: ""
        property bool danger: false
        property bool active: false
        property bool big: false
        signal clicked()
        width: big ? 40 : 30
        height: width
        radius: Look.sq ? 0 : (height / 2)
        color: danger ? (im.containsMouse ? "#e0505a" : "#b8434b")
                      : (active ? pal.fg : (im.containsMouse ? pal.cardHi : pal.surface))
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        scale: im.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Behavior on color { ColorAnimation { duration: 100 } }
        T { kind: "icon"; anchors.centerIn: parent; text: ei.icon; font.pixelSize: ei.big ? 15 : 13; color: ei.active ? "#0d0d0d" : pal.fg }
        Rectangle {
            visible: im.containsMouse && ei.tip.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: -height - 6
            width: tt.implicitWidth + 14; height: 22; radius: Look.sq ? 0 : (7)
            color: pal.fg
            z: 30
            T { id: tt; anchors.centerIn: parent; text: ei.tip; font.pixelSize: 10; font.bold: true; color: "#0d0d0d" }
        }
        MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ei.clicked() }
    }
    component EdSlider: Rectangle {
        id: es
        property string icon: ""
        property string tip: ""
        property real value: 1
        property real from: 0
        property real shown: value
        signal moved(real v)
        signal done(real v)
        onValueChanged: if (!sm.pressed) shown = value
        height: 32
        width: 186
        radius: Look.sq ? 0 : (16)
        color: pal.surface
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        T { id: si; kind: "icon"; x: 10; anchors.verticalCenter: parent.verticalCenter; text: es.icon; font.pixelSize: 12; color: "#b0b0b6" }
        T { id: sv; x: 28; anchors.verticalCenter: parent.verticalCenter; text: Math.round(es.shown * 100) + "%"; font.pixelSize: 11; color: "#e8e8ec"; width: 38 }
        Rectangle {
            id: track
            x: 70; anchors.verticalCenter: parent.verticalCenter
            width: es.width - 82; height: 8; radius: Look.sq ? 0 : (4)
            color: Qt.rgba(1, 1, 1, 0.1)
            Rectangle { width: Math.max(8, parent.width * (es.shown - es.from) / (1 - es.from)); height: parent.height; radius: Look.sq ? 0 : (4); color: pal.primary }
            MouseArea {
                id: sm
                anchors.fill: parent
                anchors.margins: -8
                cursorShape: Qt.PointingHandCursor
                function at(mx) { return Math.max(es.from, Math.min(1, es.from + (1 - es.from) * (mx - 8) / track.width)) }
                onPressed: function(m) { es.shown = at(m.x); es.moved(es.shown) }
                onPositionChanged: function(m) { if (pressed) { es.shown = at(m.x); es.moved(es.shown) } }
                onReleased: es.done(es.shown)
            }
        }
        Rectangle {
            visible: (sm.containsMouse || sm.pressed) && es.tip.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height + 6
            width: stt.implicitWidth + 14; height: 22; radius: Look.sq ? 0 : (7)
            color: pal.fg
            T { id: stt; anchors.centerIn: parent; text: es.tip; font.pixelSize: 10; font.bold: true; color: "#0d0d0d" }
        }
    }
    component EdDrop: Rectangle {
        id: dd
        property var options: []       // [[value, label], ...]
        property string current: ""
        property bool open: false
        property bool up: false         // open the list upwards
        signal chosen(string v)
        function labelOf(v) { for (let i = 0; i < options.length; i++) if (options[i][0] === v) return options[i][1]; return options.length ? options[0][1] : "" }
        height: 32
        width: 140
        radius: Look.sq ? 0 : (16)
        color: dmo.containsMouse || open ? pal.cardHi : pal.surface
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        z: open ? 40 : 0
        T { x: 12; anchors.verticalCenter: parent.verticalCenter; text: Tr.t(dd.labelOf(dd.current)); font.pixelSize: 12 }
        T { kind: "icon"; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: dd.open ? "" : ""; font.pixelSize: 10; color: "#b0b0b6" }
        MouseArea { id: dmo; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dd.open = !dd.open }
        Rectangle {
            visible: dd.open
            y: dd.up ? -height - 6 : parent.height + 6
            width: parent.width
            height: optCol.implicitHeight + 8
            radius: Look.sq ? 0 : (10)
            color: pal.surface
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.1)
            Column {
                id: optCol
                x: 4; y: 4
                width: parent.width - 8
                Repeater {
                    model: dd.options
                    delegate: Rectangle {
                        width: optCol.width; height: 30; radius: Look.sq ? 0 : (7)
                        color: om.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        T { x: 10; anchors.verticalCenter: parent.verticalCenter; text: Tr.t(modelData[1]); font.pixelSize: 12; font.bold: modelData[0] === dd.current }
                        T { visible: modelData[0] === dd.current; kind: "icon"; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: ""; font.pixelSize: 10 }
                        MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { dd.open = false; dd.chosen(modelData[0]) } }
                    }
                }
            }
        }
    }

    // a soft click on every button here (Settings > Sfx & sounds)
    SfxTap { visible: ed.visible }
}
