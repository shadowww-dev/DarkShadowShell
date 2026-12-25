import QtQuick 2.15

// DarkShadowShell Reimagined: the login screen (SDDM). V8.40: the shell's Depth lock screen, here too (DepthFace.qml): your
// wallpaper with the drawn clock behind the person in it. It needs Qt 6 (QtQuick.Shapes); with a Qt 5 SDDM, when anything in it
// cannot be loaded, or when you picked one of the older clocks, Classic.qml stands here: that one needs QtQuick and nothing else.
// So there is always a way to sign in.
Rectangle {
    id: main
    width: 1920
    height: 1080
    color: "black"
    readonly property string style: { const v = config["clockStyle"]; return v !== undefined && v !== null && String(v).length > 0 ? String(v) : "depth" }
    property bool failed: false
    Loader {
        id: face
        anchors.fill: parent
        focus: true
        source: main.style === "depth" && !main.failed ? "DepthFace.qml" : "Classic.qml"
        onStatusChanged: if (status === Loader.Error && !main.failed) main.failed = true
        onLoaded: item.forceActiveFocus()
    }
    Connections {
        target: Qt.inputMethod
        function onVisibleChanged() { main.noKeys() }
    }
    // the big on-screen keyboard (qtvirtualkeyboard) is put away as soon as it opens; virtualKeyboard=true in theme.conf leaves
    // it for a touch screen
    function noKeys() { if (Qt.inputMethod.visible && String(config["virtualKeyboard"]) !== "true") Qt.inputMethod.hide() }
}
