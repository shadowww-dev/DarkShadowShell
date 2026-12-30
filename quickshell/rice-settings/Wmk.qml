pragma Singleton
import Quickshell
import QtQuick

// The window manager this window runs in (V9.7.1). told: niri or MangoWM, which get a config of their own from these settings
// (rice-niri, rice-mango); Hyprland is asked and told live.
Singleton {
    readonly property bool umbriel: !!Quickshell.env("UMBRIEL_SOCKET")
    readonly property bool niri: !umbriel && !!Quickshell.env("NIRI_SOCKET")
    readonly property bool mango: !umbriel && !niri && !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") && !!Quickshell.env("MANGO_INSTANCE_SIGNATURE")
    readonly property bool told: niri || mango
    readonly property bool hypr: !umbriel && !told
    readonly property string name: umbriel ? "Umbriel" : niri ? "niri" : mango ? "MangoWM" : "Hyprland"
}
