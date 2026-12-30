import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    PanelWindow {
        id: panel

        readonly property string home: Quickshell.env("HOME")
        property var palette: ({})
        readonly property color foreground: palette.on_surface ?? "#f0f3ff"
        readonly property color actionColor: palette.primary ?? "#b9d1ff"
        readonly property color actionText: palette.on_primary ?? "#24324e"

        implicitWidth: Math.min(720, screen ? screen.width - 32 : 720)
        implicitHeight: implicitWidth / 2
        color: "transparent"
        visible: glass.maskReady
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "darkshadow-liquid-launcher-preview"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        BackgroundEffect.blurRegion: glass.blurRegion
        mask: glass.blurRegion

        FileView {
            path: panel.home + "/.config/rice/palette.json"
            printErrors: false
            onLoaded: {
                try {
                    panel.palette = JSON.parse(text())
                } catch (error) {
                    console.warn("Could not read the DarkShadow palette:", error)
                }
            }
        }

        LiquidGlass {
            id: glass
            width: panel.implicitWidth
            height: panel.implicitHeight
            surfaceColor: panel.palette.surface ?? "#151922"
            accentColor: panel.actionColor
        }

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Qt.quit()

            Column {
                x: 85 * glass.scaleFactor
                y: (glass.height - height) / 2 - 8 * glass.scaleFactor
                spacing: 22 * glass.scaleFactor

                Text {
                    text: "Приложения"
                    color: panel.foreground
                    font.pixelSize: 45 * glass.scaleFactor
                    font.weight: Font.DemiBold
                }

                Controls.Button {
                    id: search
                    text: "Открыть поиск"
                    focus: true
                    implicitWidth: 260 * glass.scaleFactor
                    implicitHeight: 52 * glass.scaleFactor
                    onClicked: {
                        Quickshell.execDetached([panel.home + "/.local/bin/rice-launch"])
                        Qt.quit()
                    }
                    Keys.onReturnPressed: clicked()

                    contentItem: Text {
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: search.text
                        color: panel.actionText
                        font.pixelSize: 18 * glass.scaleFactor
                        font.weight: Font.DemiBold
                    }

                    background: Rectangle {
                        radius: height / 2
                        color: search.down ? Qt.darker(panel.actionColor, 1.14) : panel.actionColor
                        border.color: panel.foreground
                        border.width: search.visualFocus ? 2 : 0
                    }
                }
            }

            Controls.Button {
                id: close
                x: 479 * glass.scaleFactor
                y: 87 * glass.scaleFactor
                implicitWidth: 46 * glass.scaleFactor
                implicitHeight: implicitWidth
                text: "Закрыть"
                onClicked: Qt.quit()

                contentItem: Text {
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "×"
                    color: panel.foreground
                    font.pixelSize: 27 * glass.scaleFactor
                }

                background: Rectangle {
                    radius: height / 2
                    color: Qt.alpha(panel.foreground, close.hovered ? 0.19 : 0.09)
                    border.color: panel.foreground
                    border.width: close.visualFocus ? 2 : 0
                }
            }
        }
    }
}
