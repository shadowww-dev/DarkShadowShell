import QtQuick

// Desktop widget "Big words" (V8.20): the line that is being sung, written big on your wallpaper; its words rise in one after
// another and fill with color as they are sung, the next line waits below. Nothing shows while there are no words.
Item {
    id: wo
    property var pal: null
    property real bg: 1
    property bool running: true
    property bool middle: false              // style: in the middle, or from the left
    LyricsUser { active: wo.running && !Look.covered }
    readonly property bool sample: Look.editHost !== null && Lyrics.lines.length === 0
    readonly property bool has: Player.has && Lyrics.lines.length > 0
    readonly property color main: pal && pal.light ? "#15151a" : "white"
    opacity: has || sample ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 500 } }
    visible: opacity > 0.01
    Card { anchors.fill: parent; k: 0; pal: null; visible: false }
    LyricLine { id: ll; visible: !wo.sample; width: parent.width; height: 190; size: 58; minSize: 30; maxRows: 3; lift: 34; align: wo.middle ? Text.AlignHCenter : Text.AlignLeft
        sung: wo.pal ? wo.pal.primary : "white"; dim: Qt.rgba(wo.main.r, wo.main.g, wo.main.b, 0.92); family: Fonts.title; live: wo.running && !Look.covered }
    T { visible: wo.sample; width: parent.width; height: 190; verticalAlignment: Text.AlignVCenter; wrapMode: Text.WordWrap; horizontalAlignment: wo.middle ? Text.AlignHCenter : Text.AlignLeft; text: Tr.t("The words of your song, big"); font.pixelSize: 58; font.weight: Font.ExtraBold; color: wo.main }
    T { y: 208; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; horizontalAlignment: wo.middle ? Text.AlignHCenter : Text.AlignLeft; font.pixelSize: 26; font.weight: Font.Bold; color: wo.main; opacity: 0.5
        text: wo.sample ? Tr.t("and the next line below") : Lyrics.textAt(Lyrics.cur + 1) }
}
