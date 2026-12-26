import QtQuick

// A section: a tonal circle with a symbol for it, its name and a short line under it (V4.88). The symbol comes from
// the words of the name (in English, also when Settings speaks another language); `sym` and `icon` pick one.
Item {
    id: st
    property string text: ""
    property string sub: ""
    property string sym: ""
    property string icon: ""
    property real topPadding: 22
    readonly property string pick: sym.length ? sym : Symbols.of(I18n.en(text))
    width: parent ? parent.width : 400
    height: topPadding + Math.max(44, col.implicitHeight) + 6

    // the symbol in a tonal circle; one with no symbol of its own gets a spark, never an empty circle (V8.30)
    Rectangle {
        id: badge
        x: 4; y: st.topPadding
        width: 44; height: 44; radius: M3.sq ? 0 : (15 * M3.shapeK)
        color: M3.tone.box
        Icon { anchors.centerIn: parent; name: st.pick !== "" ? st.pick : (st.icon !== "" ? "" : "auto_awesome"); glyph: st.icon; size: 21; color: M3.tone.inkBox }
    }
    Column {
        id: col
        x: badge.x + badge.width + 14
        y: st.topPadding + (st.sub.length ? 0 : 10)
        width: st.width - x - 4
        spacing: 2
        T { kind: "title"; text: st.text; font.pixelSize: 19; font.weight: Font.DemiBold; color: M3.ink; width: parent.width; elide: Text.ElideRight }
        T { kind: "reading"; visible: st.sub.length > 0; text: st.sub; color: M3.inkDim; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap }
    }
}
