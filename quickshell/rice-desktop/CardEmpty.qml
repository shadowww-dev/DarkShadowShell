import QtQuick

// V8.20: nothing to show in a card: an icon in your shape, a line under it. busy: it turns fast.
Column {
    id: em
    property var bp: null
    property string icon: ""
    property string text: ""
    property bool busy: false
    anchors.centerIn: parent; spacing: 12
    Item { anchors.horizontalCenter: parent.horizontalCenter; width: 74; height: 74
        Blob { anchors.fill: parent; kind: Look.shape; color: em.bp.cont; SlowSpin { turn: 360; period: em.busy ? 2400 : 40000; running: em.visible && em.bp.open } }
        MIcon { anchors.centerIn: parent; size: 30; name: em.icon; glyph: ""; color: em.bp.inkCont } }
    Text { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, 300); horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: em.text; color: em.bp.dim; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
}
