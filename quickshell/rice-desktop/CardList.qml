import QtQuick

// V8.20: the scrolling part of a card: what is inside stacks in a column, it scrolls softly and its edge fades out while there
// is more below.
Item {
    id: cl
    property var bp: null
    property color back: bp ? (bp.hug ? bp.hugFill : bp.pal.surface) : "transparent"
    property real maxH: 300
    default property alias content: col.data
    property alias spacing: col.spacing
    implicitHeight: Math.min(maxH, col.implicitHeight); height: implicitHeight
    Flickable {
        id: fl
        anchors.fill: parent; clip: true; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds; interactive: contentHeight > height
        SmoothWheel { flick: fl; step: 90 }
        Column { id: col; width: fl.width; spacing: 6 }
    }
    // how far you are, as a thin line that shows while it moves
    Rectangle { visible: fl.contentHeight > fl.height + 1; anchors.right: parent.right; anchors.rightMargin: -8; width: 3; radius: 1.5; color: cl.bp ? cl.bp.dim : "gray"; opacity: 0.45
        height: Math.max(24, fl.height * fl.height / Math.max(1, fl.contentHeight)); y: (fl.height - height) * (fl.contentY / Math.max(1, fl.contentHeight - fl.height)) }
}
