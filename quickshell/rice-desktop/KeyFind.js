.pragma library
// Finding a key by typing it: "super + w", "super w", "win shift s", "ctrl alt strzałki". Used by the sheet
// (SUPER + /) and Settings > Keybinds; the same file is in both (tests/same.sh).
const NAMES = {
    win: "super", mod: "super", meta: "super", windows: "super", "super": "super", control: "ctrl", ctl: "ctrl", ctrl: "ctrl", alt: "alt", shift: "shift",
    enter: "return", "return": "return", esc: "escape", spacja: "space", spacebar: "space", prtsc: "print", printscreen: "print", dot: ".", period: ".", kropka: ".",
    slash: "/", strzałki: "arrows", strzalki: "arrows", arrow: "arrows", strzałka: "arrows", strzalka: "arrows", lewo: "left", prawo: "right", góra: "up", gora: "up", dół: "down", dol: "down",
    kółko: "wheel", kolko: "wheel", scroll: "wheel", mysz: "mouse", myszka: "mouse", głośność: "volume", glosnosc: "volume", jasność: "brightness", jasnosc: "brightness"
}
const MODS = { "super": 1, ctrl: 1, alt: 1, shift: 1 }
function words(s) {
    // " + " joins keys; a plus that is a key itself is not one of ours
    return s.toLowerCase().split(/[\s+]+/).filter(function(x) { return x !== "" }).map(function(x) { return NAMES[x] || x })
}
// is this a key being typed, and not words about what it does?
function isKeys(q) {
    const w = words(q)
    if (w.length === 0) return false
    return MODS[w[0]] === 1 || /\+/.test(q) || /^f\d{1,2}$/.test(w[0]) || w[0] === "print"
}
// 0: no; 1: has all of them; 2: exactly these keys
function match(keys, q) {
    const w = words(q), k = words(keys.replace(/…/g, " … "))
    const free = k.filter(function(x) { return x !== "/" || /\+\s*\/\s*$/.test(keys) })
    const digits = k.indexOf("…") >= 0
    for (let i = 0; i < w.length; i++) {
        const last = i === w.length - 1
        const ok = free.some(function(x) { return x === w[i] || (last && !MODS[w[i]] && w[i].length > 1 && x.indexOf(w[i]) === 0) || (last && w[i].length > 2 && x.indexOf(w[i]) === 0)
            || (w[i] === "arrows" && /^(left|right|up|down)$/.test(x)) || (/^(left|right|up|down)$/.test(w[i]) && x === "arrows") })
            || (digits && /^\d$/.test(w[i]))
        if (!ok) return 0
    }
    const mods = function(l) { return l.filter(function(x) { return MODS[x] === 1 }).sort().join() }
    return mods(w) === mods(k) && w.length > mods(w).split(",").length && w.some(function(x) { return !MODS[x] }) ? 2 : 1
}
