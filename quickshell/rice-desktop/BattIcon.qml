import QtQuick
import QtQuick.Shapes

// The battery, Material 3 style (the bar, the dock, the battery menu; Settings has the same file for its pictures).
// kind: pixel (the number inside, like on Google's Pixels), capsule, ring, upright, outline, segments, number.
// V9.1.3: in the color of your wallpaper, also while it charges (a bolt, a lighter tone) and in Power saver (a plus); red when
// it is nearly empty. signs: the old colors, green while it charges and amber in Power saver.
Item {
    id: bi
    property string kind: "pixel"
    property real pct: 100
    property bool charging: false
    property bool saver: false
    property real s: 18                       // how tall it is
    property color fg: "#F6F5F4"              // the text beside it, the empty part
    property color accent: fg                 // the full part, when nothing is special
    property bool signs: false
    property string family: "Google Sans Flex"
    readonly property bool low: !charging && pct <= 15
    readonly property bool bright: 0.3 * accent.r + 0.59 * accent.g + 0.11 * accent.b > 0.5
    readonly property color tone: low ? (bright ? "#FF8A80" : "#C4382F") : signs && charging ? "#8FD9A8" : signs && saver ? "#F5C860"
        : charging ? (bright ? Qt.tint(accent, "#40FFFFFF") : Qt.tint(accent, "#30000000")) : accent
    readonly property color ink: 0.3 * tone.r + 0.59 * tone.g + 0.11 * tone.b > 0.5 ? "#15191B" : "#FFFFFF"
    readonly property color empty: Qt.rgba(fg.r, fg.g, fg.b, 0.26)
    readonly property bool mark: charging || saver
    // it glides to a new level
    property real level: Math.max(0, Math.min(100, pct))
    Behavior on level { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    readonly property string num: String(Math.round(pct))

    implicitWidth: ld.item ? ld.item.width : 0
    implicitHeight: s
    width: implicitWidth; height: implicitHeight

    component Num: Text { font.family: bi.family; font.weight: Font.Bold; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter }
    // the bolt (charging) and the plus (Power saver)
    component Mark: Shape {
        id: mk
        property color col: bi.tone
        width: bi.s * 0.5; height: bi.s * 0.86
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: bi.s * 0.09; strokeColor: mk.col; joinStyle: ShapePath.RoundJoin; fillColor: mk.col
            PathSvg { path: {
                const w = mk.width, h = mk.height
                if (bi.charging) return "M" + w * 0.62 + " " + h * 0.06 + " L" + w * 0.1 + " " + h * 0.57 + " L" + w * 0.44 + " " + h * 0.57 + " L" + w * 0.36 + " " + h * 0.94 + " L" + w * 0.9 + " " + h * 0.42 + " L" + w * 0.55 + " " + h * 0.42 + " Z"
                const a = w * 0.08, m = w / 2, y = h / 2, t = w * 0.13
                return "M" + (m - t) + " " + (y - m + a) + " H" + (m + t) + " V" + (y - t) + " H" + (w - a) + " V" + (y + t) + " H" + (m + t) + " V" + (y + m - a) + " H" + (m - t) + " V" + (y + t) + " H" + a + " V" + (y - t) + " H" + (m - t) + " Z"
            } }
        }
    }
    // a body that fills from the left, the number over both parts in the color that reads on each
    component Body: Item {
        id: bd
        property real r: height * 0.34
        property string text: bi.num
        property real px: height * 0.74
        readonly property real fw: Math.max(bd.r, width * bi.level / 100)
        Rectangle { anchors.fill: parent; radius: bd.r; color: bi.empty }
        Rectangle {
            width: bd.fw; height: parent.height; color: bi.tone
            topLeftRadius: bd.r; bottomLeftRadius: bd.r
            topRightRadius: Math.max(bd.height * 0.1, bd.r - (bd.width - bd.fw)); bottomRightRadius: topRightRadius
            Behavior on color { ColorAnimation { duration: 300 } }
        }
        // (each color only over its own part: one under the other gave the digits a light edge)
        Item { x: bd.fw; width: bd.width - bd.fw; height: parent.height; clip: true
            Num { x: -bd.fw; width: bd.width; height: bd.height; text: bd.text; color: bi.fg; font.pixelSize: bd.px } }
        Item { width: bd.fw; height: parent.height; clip: true
            Num { width: bd.width; height: bd.height; text: bd.text; color: bi.ink; font.pixelSize: bd.px } }
    }

    Loader {
        id: ld
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: ({ pixel: cPixel, capsule: cCapsule, ring: cRing, upright: cUpright, outline: cOutline, segments: cSegments, number: cNumber })[bi.kind] || cPixel
    }

    Component { id: cPixel
        Item {
            width: bd1.width + bi.s * (bi.mark ? 0.62 : 0.2); height: bi.s
            Body { id: bd1; width: bi.s * 1.78; height: bi.s * 0.92; anchors.verticalCenter: parent.verticalCenter }
            Rectangle { visible: !bi.mark; x: bd1.width + bi.s * 0.07; anchors.verticalCenter: parent.verticalCenter; width: bi.s * 0.12; height: bi.s * 0.4
                topRightRadius: width; bottomRightRadius: width; color: bi.level >= 99 ? bi.tone : bi.empty }
            Mark { visible: bi.mark; x: bd1.width + bi.s * 0.1; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Component { id: cCapsule
        Item {
            width: bd2.width; height: bi.s
            Body { id: bd2; width: bi.s * (bi.mark ? 2.9 : 2.5); height: bi.s; r: height / 2; text: (bi.mark ? "   " : "") + bi.num + "%"; px: height * 0.66 }
            Mark { visible: bi.mark; x: bi.s * 0.34; anchors.verticalCenter: parent.verticalCenter; scale: 0.8; col: bd2.fw > bi.s * 0.8 ? bi.ink : bi.fg }
        }
    }
    Component { id: cRing
        Item {
            width: bi.s * 1.34; height: width
            Shape {
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeWidth: bi.s * 0.14; strokeColor: bi.empty; fillColor: "transparent"
                    PathAngleArc { centerX: bi.s * 0.67; centerY: bi.s * 0.67; radiusX: bi.s * 0.58; radiusY: radiusX; startAngle: 0; sweepAngle: 360 } }
                ShapePath { strokeWidth: bi.s * 0.14; strokeColor: bi.tone; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: bi.s * 0.67; centerY: bi.s * 0.67; radiusX: bi.s * 0.58; radiusY: radiusX; startAngle: -90; sweepAngle: Math.max(1, 3.6 * bi.level) } }
            }
            Num { anchors.fill: parent; text: bi.num; color: bi.mark ? bi.tone : bi.fg; font.pixelSize: bi.s * (bi.num.length > 2 ? 0.44 : 0.56) }
        }
    }
    Component { id: cUpright
        Row {
            spacing: bi.s * 0.3
            Item { width: bi.s * 0.62; height: bi.s; anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: parent.width * 0.44; height: bi.s * 0.14; topLeftRadius: height / 2; topRightRadius: height / 2; color: bi.level >= 99 ? bi.tone : bi.empty }
                Rectangle { id: ub; y: bi.s * 0.14; width: parent.width; height: bi.s * 0.86; radius: bi.s * 0.16; color: bi.empty }
                Rectangle { readonly property real fh: Math.max(ub.radius, ub.height * bi.level / 100)
                    y: ub.y + ub.height - fh; width: parent.width; height: fh; color: bi.tone
                    bottomLeftRadius: ub.radius; bottomRightRadius: ub.radius; topLeftRadius: Math.max(1, ub.radius - (ub.height - fh)); topRightRadius: topLeftRadius }
                Mark { visible: bi.mark; anchors.centerIn: ub; scale: 0.62; col: bi.level > 45 ? bi.ink : bi.fg }
            }
            Num { anchors.verticalCenter: parent.verticalCenter; text: bi.num + "%"; color: bi.fg; font.pixelSize: bi.s * 0.7; font.weight: Font.DemiBold }
        }
    }
    Component { id: cOutline
        Row {
            spacing: bi.s * 0.3
            Item { width: bi.s * 1.5; height: bi.s * 0.76; anchors.verticalCenter: parent.verticalCenter
                Rectangle { id: ob; width: parent.width - bi.s * 0.16; height: parent.height; radius: bi.s * 0.24; color: "transparent"; border.width: Math.max(1.4, bi.s * 0.09); border.color: Qt.rgba(bi.fg.r, bi.fg.g, bi.fg.b, 0.62) }
                Rectangle { readonly property real g: ob.border.width + bi.s * 0.08; x: g; y: g; height: ob.height - 2 * g; width: Math.max(height * 0.4, (ob.width - 2 * g) * bi.level / 100); radius: bi.s * 0.1; color: bi.tone }
                Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: bi.s * 0.1; height: bi.s * 0.3; radius: width / 2; color: ob.border.color }
                Mark { visible: bi.mark; anchors.centerIn: ob; scale: 0.6; col: bi.level > 55 ? bi.ink : bi.fg }
            }
            Num { anchors.verticalCenter: parent.verticalCenter; text: bi.num + "%"; color: bi.fg; font.pixelSize: bi.s * 0.7; font.weight: Font.DemiBold }
        }
    }
    Component { id: cSegments
        Row {
            spacing: bi.s * 0.3
            Row { anchors.verticalCenter: parent.verticalCenter; spacing: bi.s * 0.11
                Repeater { model: 5
                    delegate: Rectangle {
                        required property int index
                        // how full this part is
                        readonly property real k: Math.max(0, Math.min(1, (bi.level - index * 20) / 20))
                        width: bi.s * 0.2; height: bi.s * 0.72; radius: width / 2; color: bi.empty
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: parent.height * parent.k; radius: width / 2; color: bi.tone; visible: parent.k > 0.05 }
                    } }
            }
            Mark { visible: bi.mark; anchors.verticalCenter: parent.verticalCenter; scale: 0.8 }
            Num { anchors.verticalCenter: parent.verticalCenter; text: bi.num + "%"; color: bi.fg; font.pixelSize: bi.s * 0.7; font.weight: Font.DemiBold }
        }
    }
    Component { id: cNumber
        Row {
            spacing: bi.s * 0.12
            Mark { visible: bi.mark; anchors.verticalCenter: parent.verticalCenter; scale: 0.84 }
            Num { anchors.verticalCenter: parent.verticalCenter; text: bi.num + "%"; color: bi.mark || bi.low ? bi.tone : bi.accent; font.pixelSize: bi.s * 0.8 }
        }
    }
}
