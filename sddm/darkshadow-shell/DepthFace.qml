import QtQuick
import "Words.js" as Words

// The login screen as the shell's Depth lock screen: your wallpaper itself, the drawn clock behind the person (or tree, or
// mountain) in it, your name and the power button at the bottom. A key or a click: the picture comes closer and goes soft, your
// picture rises and the field opens. What you type are little shapes. rice-sddm sync brings the picture, its cutout, its soft
// copy, the colors and the clock of your lock screen.
Item {
    id: root
    function cfg(k, d) { const v = config[k]; return v !== undefined && v !== null && String(v).length > 0 ? String(v) : d }
    function num(k, d) { const v = parseFloat(cfg(k, "")); return isNaN(v) ? d : v }
    function file(k) { const p = cfg(k, ""); return p === "" ? "" : (p.indexOf("/") === 0 ? "file://" + p : p) }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function tr(t) { return Words.tr(lang, t) }
    readonly property Item self: root
    readonly property string lang: cfg("lang", "en")
    readonly property var loc: Qt.locale(lang === "en" ? "en_US" : lang.replace("-", "_"))
    readonly property color primary: cfg("primary", "#b7c8e8")
    readonly property color inkPrimary: cfg("onPrimary", "#20314c")
    readonly property color cont: cfg("primaryContainer", "#374863")
    readonly property color inkCont: cfg("onPrimaryContainer", "#d6e3ff")
    readonly property color surface: cfg("surface", "#111318")
    readonly property color high: cfg("surfaceHigh", "#282a2f")
    readonly property color highest: cfg("surfaceHighest", "#33353a")
    readonly property color fg: cfg("onSurface", "#e2e2e9")
    readonly property color dim: cfg("onSurfaceVariant", "#c4c6d0")
    readonly property string shape: cfg("shape", "cookie")
    readonly property color bad: "#ff8a80"
    readonly property real k: Math.max(0.6, Math.min(2.4, height / 1000))
    FontLoader { id: shellFont; source: root.file("font") }
    readonly property string fontName: shellFont.status === FontLoader.Ready ? shellFont.name : "sans-serif"
    readonly property string soft: file("backgroundBlur")

    // ---------- the way in, the password view, the way out ----------
    property real t: 0
    NumberAnimation on t { from: 0; to: 1; duration: 1700; running: bg.status !== Image.Loading || late.over }
    Timer { id: late; property bool over: false; interval: 1500; running: true; onTriggered: over = true }
    function ease(x) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, x)), 4) }
    function part(a, b) { return ease((t - a) / (b - a)) }
    property bool awake: false
    property real q: awake ? 1 : 0
    Behavior on q { NumberAnimation { duration: 560; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] } }
    function lp(a, b) { return Math.max(0, Math.min(1, (q - a) / (b - a))) }
    property real gone: 0
    NumberAnimation { id: goneA; target: root; property: "gone"; to: 1; duration: 420; easing.type: Easing.InCubic }
    property string phase: "idle"                 // idle | checking | wrong | done
    property string message: ""
    function wake() { if (phase === "done") return; if (!awake) awake = true; pw.forceActiveFocus(); idle.restart() }
    function rest() { if (pw.text.length === 0 && phase !== "checking" && phase !== "done") { awake = false; message = ""; phase = "idle"; list.open = false; root.forceActiveFocus() } }
    Timer { id: idle; interval: 30000; onTriggered: root.rest() }

    // ---------- who, and which desktop (the models give their data only to delegates) ----------
    property int userAt: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessAt: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    Repeater { id: users; model: userModel; delegate: Item { visible: false; property string uname: model.name; property string rname: model.realName || ""; property string uicon: model.icon || "" } }
    Repeater { id: sess; model: sessionModel; delegate: Item { visible: false; property string sname: model.name } }
    readonly property var me: users.count > userAt ? users.itemAt(userAt) : null
    readonly property string userName: me ? me.uname : (userModel.lastUser || "")
    readonly property string userShown: { const n = me && me.rname.length > 0 ? me.rname : userName; return n.charAt(0).toUpperCase() + n.slice(1) }
    function pics(u) { const d = cfg("avatarDir", ""), l = []; if (!u) return l; if (d !== "") l.push(d + "/" + u.uname + ".png"); if (u.uicon) l.push(u.uicon); return l }
    function pickUser(i) { if (i < 0 || i >= users.count || i === userAt) return; userAt = i; pw.text = ""; message = ""; phase = "idle"; bump.restart(); pw.forceActiveFocus() }

    function login() {
        if (phase === "checking" || phase === "done") return
        if (pw.text.length === 0) { shakeA.restart(); return }
        phase = "checking"; message = ""
        sddm.login(userName, pw.text, sessAt)
    }
    Connections {
        target: sddm
        function onLoginFailed() { root.phase = "wrong"; root.message = root.tr("That's not the password"); pw.text = ""; shakeA.restart(); calm.restart(); pw.forceActiveFocus() }
        function onLoginSucceeded() { root.phase = "done"; root.message = ""; live.leaving = true; goneA.start() }
    }
    Timer { id: calm; interval: 1600; onTriggered: if (root.phase === "wrong") root.phase = "idle" }

    // ---------- the wallpaper ----------
    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: root.cont } GradientStop { position: 1; color: root.surface } } }
    Image {
        id: bg
        anchors.fill: parent
        source: root.file("background"); fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
        opacity: status === Image.Ready ? 1 : 0
        scale: 1.07 - 0.07 * root.part(0, 1) + 0.05 * root.q + 0.03 * root.gone
    }
    // a live wallpaper plays over its picture, on the main screen only (each screen decoded it: issue #33); without QtMultimedia
    // the picture stays
    Loader {
        id: live
        anchors.fill: parent
        readonly property string file: root.cfg("backgroundVideo", "")
        property bool leaving: false
        active: file !== "" && !leaving && (typeof primaryScreen === "undefined" || primaryScreen === true)
        source: "LiveBg6.qml"
        onLoaded: item.file = file
        opacity: item && item.playing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 600 } }
        scale: bg.scale
    }
    Rectangle { anchors.fill: parent; color: "black"; opacity: root.num("d_dim", 0.08) }
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.height * 0.4
        gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.42) } } }

    // ---------- the clock ----------
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    function two(n) { return n < 10 ? "0" + n : "" + n }
    readonly property string hh: cfg("clock24", "true") !== "false" ? two(now.getHours()) : String((now.getHours() + 11) % 12 + 1)
    readonly property string mm: two(now.getMinutes())
    readonly property string dateText: { const d = now.toLocaleDateString(loc, "dddd, d MMMM"); return d.charAt(0).toUpperCase() + d.slice(1) }
    readonly property string cut: live.item && live.item.playing ? "" : root.file("cut")
    // how much of the box the person covers, and a place where every digit can still be read (as Depth.qml on the desktop)
    readonly property string grid: cfg("depthGrid", "")
    readonly property real ratio: num("depthRatio", 16 / 9)
    function covered(x, y, w, h) {
        const s = width / Math.max(1, height), fx = s < ratio ? s / ratio : 1, fy = s > ratio ? ratio / s : 1
        const gx = function(v) { return ((v - 0.5) * fx + 0.5) * 48 }, gy = function(v) { return ((v - 0.5) * fy + 0.5) * 27 }
        const x0 = Math.max(0, Math.min(47, Math.floor(gx(x)))), x1 = Math.max(x0, Math.min(47, Math.ceil(gx(x + w)) - 1))
        const y0 = Math.max(0, Math.min(26, Math.floor(gy(y)))), y1 = Math.max(y0, Math.min(26, Math.ceil(gy(y + h)) - 1))
        let a = 0, n = 0
        for (let j = y0; j <= y1; j++) for (let i = x0; i <= x1; i++) { a += Number(grid.charAt(1 + j * 48 + i)); n++ }
        return n > 0 ? a / (9 * n) : 0
    }
    readonly property var spot: {
        const x = num("d_x", -1), y = num("d_y", -1), free = { x: 0.5, y: 0.32, f: 1 }
        if (x >= 0 && y >= 0) return { x: x, y: y, f: 1 }
        if (cut === "" || grid.length < 1297 || width < 10) return free
        let best = null
        const w0 = base.implicitWidth / width, h0 = base.implicitHeight / height, digits = base.boxes
        for (const f of [1, 0.88, 0.76, 0.66, 0.56]) {
            const w = w0 * f, h = h0 * f
            if (w > 0.94) continue
            for (let cy = 0.085 + h / 2; cy <= 0.6; cy += 0.025)
                for (let cx = w / 2 + 0.03; cx <= 1 - w / 2 - 0.029; cx += 0.02) {
                    let worst = 0, all = 0
                    for (const d of digits) { const c = covered(cx - w / 2 + d.x * w, cy - h / 2 + d.y * h, d.w * w, d.h * h); worst = Math.max(worst, c); all += c / digits.length }
                    const s = -Math.abs(cx - 0.5) * 0.5 - Math.abs(cy - 0.3) * 0.7 - (1 - f) * 1.3 - Math.max(0, worst - 0.3) * 5 + Math.min(all, 0.14) * 2.4
                    if (best === null || s > best.s) best = { x: cx, y: cy, f: f, s: s }
                }
        }
        return best || free
    }
    Digits { id: base; visible: false; live: false; points: 2; text: root.hh + root.mm; look: digits.look; stack: digits.stack; size: Math.round(root.height * root.num("d_size", 0.32)); tall: digits.tall }
    Item {
        id: clock
        width: digits.implicitWidth; height: digits.implicitHeight
        x: Math.round(Math.max(0, Math.min(root.width - width, root.spot.x * root.width - width / 2)))
        y: Math.round(Math.max(0, Math.min(root.height - height, root.spot.y * root.height - height / 2)))
        opacity: (1 - root.q) * (1 - root.gone); visible: opacity > 0
        scale: 1 - 0.12 * root.q
        transform: Translate { y: -60 * root.k * root.q }
        Digits {
            id: digits
            text: root.hh + root.mm
            look: root.cfg("d_look", "line"); stack: root.cfg("d_stack", "false") === "true"
            size: Math.round(base.size * root.spot.f); tall: root.num("d_tall", 2)
            colA: root.cfg("d_color", "accent") === "white" ? "#ffffff" : root.primary
            colB: root.cfg("d_color", "accent") === "full" ? root.primary : "#ffffff"
            draw: root.part(0.18, 0.95)
        }
    }
    Image {
        anchors.fill: parent; visible: root.cut !== "" && bg.status === Image.Ready
        source: root.cut; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
        opacity: status === Image.Ready ? 1 - root.q : 0
        scale: 1.1 - 0.1 * root.part(0, 1) + 0.09 * root.q + 0.06 * root.gone
    }
    Text {
        x: Math.round(Math.max(24 * root.k, Math.min(root.width - width - 24 * root.k, clock.x + (clock.width - width) / 2)))
        y: clock.y > height + 34 * root.k ? clock.y - height - Math.round(22 * root.k) : clock.y + clock.height + Math.round(20 * root.k)
        text: root.dateText; color: "white"; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.28)
        font.family: root.fontName; font.pixelSize: Math.round(23 * root.k); font.weight: Font.Medium
        opacity: root.part(0.35, 0.9) * (1 - root.q) * (1 - root.gone)
        transform: Translate { y: (1 - root.part(0.35, 0.9)) * 18 * root.k - 60 * root.k * root.q }
    }
    // the soft picture for the password view
    Image { anchors.fill: parent; source: root.soft; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? root.q : 0; scale: 1.06 + 0.05 * root.q }
    Rectangle { anchors.fill: parent; color: "black"; opacity: (root.soft !== "" ? 0.3 : 0.62) * root.q }

    MouseArea {
        anchors.fill: parent
        property real y0: 0
        onPressed: function(m) { y0 = m.y }
        onReleased: function(m) { if (list.open) { list.open = false; return } if (y0 - m.y > 40 * root.k || Math.abs(m.y - y0) < 8) root.wake() }
    }

    // ---------- resting: your name and the power button ----------
    property bool powerOpen: false
    property string armed: ""
    Timer { id: disarm; interval: 6000; onTriggered: { root.armed = ""; root.powerOpen = false } }
    function power(kind) {
        if (kind !== "sleep" && armed !== kind) { armed = kind; disarm.restart(); return }
        armed = ""; powerOpen = false
        if (kind === "sleep") sddm.suspend(); else if (kind === "restart") sddm.reboot(); else sddm.powerOff()
    }
    function openPower() { powerOpen = true; disarm.restart() }
    Item {
        id: pill
        height: Math.round(58 * root.k); width: urow.implicitWidth + Math.round(18 * root.k)
        x: Math.round((root.width - width) / 2); y: root.height - height - Math.round(56 * root.k)
        readonly property real p: root.part(0.4, 1)
        opacity: p * (1 - root.q) * (1 - root.gone); visible: opacity > 0.01
        transform: Translate { y: (1 - pill.p) * 70 * root.k - 40 * root.k * root.q }
        Glass { soft: root.soft; whole: root.width; tall: root.height; px: pill.x; py: pill.y; r: pill.height / 2; tint: root.surface; a: 0.56 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.wake() }
        Row {
            id: urow
            anchors.verticalCenter: parent.verticalCenter; x: Math.round(9 * root.k); spacing: Math.round(12 * root.k)
            Face { anchors.verticalCenter: parent.verticalCenter; width: Math.round(42 * root.k); height: width; kind: root.shape; tries: root.pics(root.me); letter: root.userShown.charAt(0); back: root.cont; ink: root.inkCont; family: root.fontName }
            Text { anchors.verticalCenter: parent.verticalCenter; text: root.userShown; color: root.fg; font.family: root.fontName; font.pixelSize: Math.round(17 * root.k); font.weight: Font.DemiBold }
            PowerRow { root: root.self; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Text {
        anchors.horizontalCenter: pill.horizontalCenter; y: pill.y + pill.height + Math.round(14 * root.k)
        text: root.tr("Press any key to sign in"); color: "white"; opacity: 0.62 * root.part(0.6, 1) * (1 - root.q) * (1 - root.gone)
        font.family: root.fontName; font.pixelSize: Math.round(13 * root.k)
    }

    // ---------- the password view ----------
    Item {
        id: lg
        anchors.fill: parent
        visible: root.q > 0.01
        opacity: 1 - root.gone; scale: 1 + 0.06 * root.gone
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round((parent.height - height) / 2 - 20 * root.k)
            spacing: Math.round(18 * root.k)
            // the time stays, small
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: Math.round(14 * root.k); opacity: root.lp(0, 0.7)
                Digits { anchors.verticalCenter: parent.verticalCenter; text: root.hh + root.mm; look: root.cfg("d_look", "line"); size: Math.round(40 * root.k); tall: 1.8; points: 30; colA: root.primary; colB: "white" }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(5 * root.k); height: width; radius: width / 2; color: root.dim }
                Text { anchors.verticalCenter: parent.verticalCenter; text: root.dateText; color: "white"; font.family: root.fontName; font.pixelSize: Math.round(19 * root.k); font.weight: Font.Medium }
            }
            Item { width: 1; height: Math.round(14 * root.k) }
            // everyone on this computer: the one who signs in is big, the others stand beside; a click brings them in
            Item {
                id: ring
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(560 * root.k); height: Math.round(150 * root.k)
                property real b: 0
                property real at: root.userAt
                Behavior on at { NumberAnimation { duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] } }
                SequentialAnimation { id: bump; NumberAnimation { target: ring; property: "b"; to: 1; duration: 60 } NumberAnimation { target: ring; property: "b"; to: 0; duration: 320; easing.type: Easing.OutBack } }
                Repeater {
                    model: users.count > 0 ? users.count : 1
                    delegate: Item {
                        id: uf
                        required property int index
                        readonly property var u: users.count > index ? users.itemAt(index) : null
                        readonly property real d: index - ring.at
                        readonly property real near: Math.max(0, 1 - Math.abs(d))
                        width: Math.round(132 * root.k); height: width
                        anchors.verticalCenter: parent.verticalCenter
                        x: (ring.width - width) / 2 + (d < 0 ? -1 : 1) * (Math.min(1, Math.abs(d)) * 128 + Math.max(0, Math.abs(d) - 1) * 78) * root.k
                        scale: (0.5 + 0.5 * near) * (0.7 + 0.3 * root.lp(0.1, 1)) * (1 + 0.045 * ring.b * near)
                        opacity: root.lp(0.1, 0.8) * (Math.abs(d) < 2.6 ? 0.55 + 0.45 * near : 0); visible: opacity > 0
                        z: near
                        Blob { anchors.centerIn: parent; width: parent.width * 1.14; height: width; kind: root.shape; visible: uf.near > 0.01
                            color: root.phase === "wrong" ? root.bad : root.primary
                            opacity: uf.near * (root.phase === "idle" ? 0.35 : 1); Behavior on opacity { NumberAnimation { duration: 240 } }
                            RotationAnimator on rotation { from: 0; to: 360; duration: 2600; loops: Animation.Infinite; running: root.phase === "checking" } }
                        Face { anchors.fill: parent; kind: root.shape; tries: root.pics(uf.u); letter: uf.u ? (uf.u.rname || uf.u.uname).charAt(0).toUpperCase() : "?"; back: root.cont; ink: root.inkCont; family: root.fontName }
                        MouseArea { anchors.fill: parent; enabled: uf.index !== root.userAt; cursorShape: Qt.PointingHandCursor; onClicked: root.pickUser(uf.index) }
                    }
                }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.tr("Welcome") + (root.userShown !== "" ? ", " + root.userShown : ""); color: "white"; opacity: root.lp(0.2, 0.9)
                font.family: root.fontName; font.pixelSize: Math.round(25 * root.k); font.weight: Font.DemiBold }
            // the field: it starts as a circle and opens to both sides
            Item {
                id: box
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(400 * root.k); height: Math.round(64 * root.k)
                property real shake: 0
                transform: Translate { x: box.shake; y: (1 - root.lp(0.2, 1)) * 40 * root.k }
                SequentialAnimation { id: shakeA
                    NumberAnimation { target: box; property: "shake"; to: -16; duration: 50 }
                    NumberAnimation { target: box; property: "shake"; to: 13; duration: 70 }
                    NumberAnimation { target: box; property: "shake"; to: -8; duration: 70 }
                    NumberAnimation { target: box; property: "shake"; to: 4; duration: 60 }
                    NumberAnimation { target: box; property: "shake"; to: 0; duration: 60 } }
                Rectangle {
                    id: field
                    anchors.centerIn: parent; height: parent.height
                    property real open: root.phase === "done" ? 0 : root.lp(0.25, 1)
                    Behavior on open { enabled: root.phase === "done"; NumberAnimation { duration: 260; easing.type: Easing.InCubic } }
                    width: height + (parent.width - height) * open; radius: height / 2; clip: true
                    opacity: root.lp(0.15, 0.6)
                    color: root.phase === "wrong" ? Qt.rgba(1, 0.42, 0.42, 0.26) : root.alpha(root.surface, 0.52)
                    Behavior on color { ColorAnimation { duration: 200 } }
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
                    // the real field; what it holds is shown as shapes
                    TextInput {
                        id: pw
                        anchors.fill: parent; opacity: 0; echoMode: TextInput.Password; enabled: root.phase !== "checking" && root.phase !== "done"
                        cursorVisible: false; selectByMouse: false
                        onTextChanged: { if (text.length > 0) { root.message = ""; if (root.phase === "wrong") root.phase = "idle"; bump.restart() } idle.restart() }
                        Keys.onReturnPressed: root.login()
                        Keys.onEnterPressed: root.login()
                        Keys.onEscapePressed: { if (list.open) list.open = false; else if (text !== "") text = ""; else root.rest() }
                        Keys.onPressed: function(e) {
                            if (users.count > 1 && text === "" && (e.key === Qt.Key_Left || e.key === Qt.Key_Right)) { root.pickUser(root.userAt + (e.key === Qt.Key_Left ? -1 : 1)); e.accepted = true }
                        }
                    }
                    Row {
                        id: dots
                        spacing: Math.round(8 * root.k); anchors.verticalCenter: parent.verticalCenter
                        readonly property int most: Math.floor((box.width - 110 * root.k) / (28 * root.k))
                        x: Math.round((box.width - go.width - width) / 2)
                        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Repeater {
                            model: Math.max(0, Math.min(pw.text.length, dots.most))
                            delegate: Item {
                                id: dot
                                required property int index
                                width: Math.round(20 * root.k); height: width
                                property real p: 0
                                Component.onCompleted: p = 1
                                Behavior on p { NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
                                readonly property real bob: root.phase === "checking" ? Math.sin(2 * Math.PI * (field.rip - index * 0.1)) : 0
                                Blob { anchors.fill: parent; kind: ["cookie6", "clover", "verysunny", "pentagon", "heart", "flower", "circle", "puffy"][dot.index % 8]
                                    color: dot.index % 3 === 1 ? "white" : root.primary; scale: 0.1 + 0.9 * dot.p; rotation: (1 - dot.p) * -140; y: -5 * root.k * Math.max(0, dot.bob) }
                            }
                        }
                    }
                    property real rip: 0
                    NumberAnimation on rip { from: 0; to: 1; duration: 1000; loops: Animation.Infinite; running: root.phase === "checking" }
                    Text { anchors.verticalCenter: parent.verticalCenter; x: Math.round((box.width - go.width - width) / 2); visible: pw.text === "" && root.phase !== "done"; opacity: root.lp(0.7, 1)
                        text: root.tr("Password"); color: root.dim; font.family: root.fontName; font.pixelSize: Math.round(16 * root.k) }
                    Rectangle {
                        id: go
                        anchors.right: parent.right; anchors.rightMargin: Math.round(7 * root.k); anchors.verticalCenter: parent.verticalCenter
                        readonly property bool on: pw.text !== "" || root.phase === "done" || root.phase === "checking"
                        width: Math.round(50 * root.k); height: width; radius: on ? width / 2 : Math.round(17 * root.k)
                        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        color: root.phase === "wrong" ? root.bad : (on ? root.primary : root.high)
                        Behavior on color { ColorAnimation { duration: 200 } }
                        Glyph { anchors.centerIn: parent; width: Math.round(24 * root.k); height: width; kind: "arrow"; color: go.on || root.phase === "wrong" ? root.inkPrimary : root.fg }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.login() }
                    }
                }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; opacity: root.lp(0.7, 1) * (root.message !== "" ? 1 : 0.6)
                text: root.message !== "" ? root.message : (keyboard.capsLock ? root.tr("Caps Lock is on") : (root.phase === "checking" ? root.tr("Signing in...") : root.tr("Esc goes back")))
                color: root.message !== "" ? root.bad : "white"; font.family: root.fontName; font.pixelSize: Math.round(14 * root.k) }
        }

        // ---------- at the bottom: the desktop and the keyboard, the power ----------
        Row {
            x: Math.round(32 * root.k); y: root.height - height - Math.round(32 * root.k) + (1 - root.lp(0.3, 1)) * 50 * root.k
            opacity: root.lp(0.3, 1); spacing: Math.round(10 * root.k)
            Chip { id: dchip; root: root.self; visible: sess.count > 0; glyph: "desktop"; label: sess.count > root.sessAt && sess.itemAt(root.sessAt) ? sess.itemAt(root.sessAt).sname : ""
                onHit: { if (sess.count > 1) list.open = !list.open; pw.forceActiveFocus() } }
            Chip { root: root.self; visible: !!keyboard.layouts && keyboard.layouts.length > 1; glyph: "keyboard"
                label: keyboard.layouts && keyboard.layouts.length > keyboard.currentLayout ? String(keyboard.layouts[keyboard.currentLayout].shortName).toUpperCase() : ""
                onHit: { keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length; pw.forceActiveFocus() } }
        }
        PowerRow { root: root.self; x: root.width - width - Math.round(34 * root.k); y: root.height - height - Math.round(34 * root.k) + (1 - root.lp(0.3, 1)) * 50 * root.k; opacity: root.lp(0.3, 1) }
        // the desktops: they rise out of the button, the marker glides to the one you pick
        Rectangle {
            id: list
            property bool open: false
            property real p: open ? 1 : 0
            Behavior on p { NumberAnimation { duration: list.open ? 380 : 200; easing.type: list.open ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1 } }
            readonly property real rh: Math.round(46 * root.k)
            width: Math.max(dchip.width, Math.round(250 * root.k)); height: Math.min(7, sess.count) * rh + Math.round(16 * root.k)
            x: Math.round(32 * root.k); y: root.height - height - Math.round(90 * root.k)
            visible: p > 0.01; opacity: Math.min(1, p * 1.5); scale: 0.86 + 0.14 * p; transformOrigin: Item.BottomLeft
            radius: Math.round(28 * root.k); color: root.alpha(root.surface, 0.94); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
            Flickable {
                x: Math.round(8 * root.k); y: x; width: parent.width - 2 * x; height: parent.height - 2 * x; contentHeight: sess.count * list.rh; clip: true; boundsBehavior: Flickable.StopAtBounds
                Rectangle { width: parent.width; height: list.rh; radius: height / 2; color: root.primary; y: root.sessAt * list.rh; Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1 } } }
                Repeater { model: sess.count
                    delegate: Item { id: si; required property int index; width: parent ? parent.width : 0; height: list.rh; y: index * list.rh
                        Rectangle { anchors.fill: parent; radius: height / 2; color: "white"; opacity: sm.containsMouse && si.index !== root.sessAt ? 0.08 : 0 }
                        Text { x: Math.round(18 * root.k); width: parent.width - 2 * x; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: sess.itemAt(si.index) ? sess.itemAt(si.index).sname : ""
                            color: si.index === root.sessAt ? root.inkPrimary : root.fg; font.family: root.fontName; font.pixelSize: Math.round(14 * root.k); font.weight: Font.Medium }
                        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.sessAt = si.index; closeL.restart(); pw.forceActiveFocus() } } } }
            }
            Timer { id: closeL; interval: 320; onTriggered: list.open = false }
        }
    }
    // out of the black
    Rectangle { anchors.fill: parent; color: "black"; opacity: 1 - root.part(0, 0.35); visible: opacity > 0 }

    focus: true
    Keys.onPressed: function(e) {
        if (root.awake) return
        root.wake()
        // the key you pressed is the first letter of the password
        if (e.text && e.text.length === 1 && e.text.charCodeAt(0) > 32) pw.insert(pw.cursorPosition, e.text)
        e.accepted = true
    }
}
