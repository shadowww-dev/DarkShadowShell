pragma Singleton
import Quickshell
import QtQuick

// The holidays, worked out here (nothing is asked online): for the Date card of the bar, the Week and the Countdown widget.
Singleton {
    id: ho
    function easter(y) { const a = y % 19, b = Math.floor(y / 100), c = y % 100, d = b >> 2, e = b % 4, f = Math.floor((b + 8) / 25), g = Math.floor((b - f + 1) / 3), h = (19 * a + b - d - g + 15) % 30, i = c >> 2, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = Math.floor((a + 11 * h + 22 * l) / 451), mo = Math.floor((h + l - 7 * m + 114) / 31); return new Date(y, mo - 1, (h + l - 7 * m + 114) % 31 + 1) }
    // [date, name, a day off]
    function of(y) {
        const E = easter(y), at = function(n) { return new Date(E.getFullYear(), E.getMonth(), E.getDate() + n) }
        if (Tr.lang.slice(0, 2) === "pl") return [
            [new Date(y, 0, 1), "Nowy Rok", true], [new Date(y, 0, 6), "Trzech Króli", true], [new Date(y, 1, 14), "Walentynki", false],
            [at(-52), "Tłusty czwartek", false], [new Date(y, 2, 8), "Dzień Kobiet", false], [E, "Wielkanoc", true], [at(1), "Poniedziałek Wielkanocny", true],
            [new Date(y, 4, 1), "Święto Pracy", true], [new Date(y, 4, 3), "Święto Konstytucji 3 Maja", true], [new Date(y, 4, 26), "Dzień Matki", false],
            [at(49), "Zielone Świątki", true], [new Date(y, 5, 1), "Dzień Dziecka", false], [at(60), "Boże Ciało", true], [new Date(y, 5, 23), "Dzień Ojca", false],
            [new Date(y, 7, 15), "Święto Wojska Polskiego", true], [new Date(y, 10, 1), "Wszystkich Świętych", true], [new Date(y, 10, 11), "Święto Niepodległości", true],
            [new Date(y, 11, 6), "Mikołajki", false], [new Date(y, 11, 24), "Wigilia", y >= 2025], [new Date(y, 11, 25), "Boże Narodzenie", true],
            [new Date(y, 11, 26), "Drugi dzień świąt", true], [new Date(y, 11, 31), "Sylwester", false]]
        return [[new Date(y, 0, 1), Tr.t("New Year's Day"), true], [new Date(y, 1, 14), Tr.t("Valentine's Day"), false], [at(-2), Tr.t("Good Friday"), false], [E, Tr.t("Easter"), true],
            [new Date(y, 4, 1), Tr.t("Labour Day"), false], [new Date(y, 9, 31), Tr.t("Halloween"), false], [new Date(y, 11, 24), Tr.t("Christmas Eve"), false],
            [new Date(y, 11, 25), Tr.t("Christmas Day"), true], [new Date(y, 11, 31), Tr.t("New Year's Eve"), false]]
    }
    // the next one after a day: [date, name, a day off]
    function next(d, onlyOff) {
        const a = new Date(d.getFullYear(), d.getMonth(), d.getDate())
        const l = of(a.getFullYear()).concat(of(a.getFullYear() + 1)).filter(function(h) { return h[0] > a && (!onlyOff || h[2]) })
        l.sort(function(x, y) { return x[0] - y[0] })
        return l[0]
    }
    function on(d) { for (const h of of(d.getFullYear())) if (h[0].getMonth() === d.getMonth() && h[0].getDate() === d.getDate()) return h; return null }
    function days(from, to) { return Math.round((Date.UTC(to.getFullYear(), to.getMonth(), to.getDate()) - Date.UTC(from.getFullYear(), from.getMonth(), from.getDate())) / 86400000) }
    function inDays(n) { return n <= 0 ? Tr.t("today") : (n === 1 ? Tr.t("tomorrow") : Tr.t("in %1 days").replace("%1", n)) }
}
