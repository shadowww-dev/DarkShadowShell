import QtQuick

// The power button: a click opens it into sleep, restart and shut down; those two ask once more.
Row {
    id: pr
    required property var root
    visible: sddm.canSuspend || sddm.canReboot || sddm.canPowerOff
    spacing: Math.round(6 * pr.root.k)
    Repeater {
        model: pr.root.powerOpen ? [["sleep", sddm.canSuspend], ["restart", sddm.canReboot], ["power", sddm.canPowerOff]].filter(function(x) { return x[1] }).map(function(x) { return x[0] }) : [""]
        delegate: Rectangle {
            id: pb
            required property string modelData
            readonly property bool red: modelData === "power"
            readonly property bool hot: modelData !== "" && pr.root.armed === modelData
            width: hot ? hotT.implicitWidth + Math.round(52 * pr.root.k) : Math.round(42 * pr.root.k); height: Math.round(42 * pr.root.k); radius: height / 2
            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            color: hot ? (red ? pr.root.bad : pr.root.primary) : (red ? Qt.rgba(1, 0.45, 0.42, pm.containsMouse ? 0.34 : 0.2) : pr.root.alpha(pm.containsMouse ? pr.root.highest : pr.root.high, 0.9))
            Behavior on color { ColorAnimation { duration: 160 } }
            property real pop: 0
            Component.onCompleted: pop = 1
            Behavior on pop { NumberAnimation { duration: 340; easing.type: Easing.OutBack } }
            scale: 0.5 + 0.5 * pop
            Glyph { x: pb.hot ? Math.round(12 * pr.root.k) : (parent.width - width) / 2; anchors.verticalCenter: parent.verticalCenter; width: Math.round(20 * pr.root.k); height: width; kind: pb.modelData === "" ? "power" : pb.modelData
                color: pb.hot ? (pb.red ? "#3b0a0a" : pr.root.inkPrimary) : (pb.red ? "#ffb4ab" : pr.root.fg) }
            Text { id: hotT; visible: pb.hot; x: Math.round(38 * pr.root.k); anchors.verticalCenter: parent.verticalCenter; text: pr.root.tr("Sure?"); color: pb.red ? "#3b0a0a" : pr.root.inkPrimary; font.family: pr.root.fontName; font.pixelSize: Math.round(13 * pr.root.k); font.weight: Font.DemiBold }
            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (pb.modelData === "") pr.root.openPower(); else pr.root.power(pb.modelData) } }
        }
    }
}
