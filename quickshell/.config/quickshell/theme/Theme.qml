pragma Singleton
import QtQuick

QtObject {
    // Catppuccin Mocha palette matching Hyprland
    readonly property color crust: "#11111b"
    readonly property color mantle: "#181825"
    readonly property color base: "#1e1e2e"
    readonly property color surface0: "#313244"
    readonly property color surface1: "#45475a"
    readonly property color surface2: "#585b70"

    // Translucent top bar surfaces so the wallpaper shows through slightly
    readonly property color barBg: "#dc181825"
    readonly property color barBorder: "#c4313244"
    readonly property color barPillBg: "#e61e1e2e"
    readonly property color barPillHover: "#ee313244"

    readonly property color text: "#cdd6f4"
    readonly property color subtext: "#a6adc8"
    readonly property color muted: "#6c7086"

    readonly property color accent: "#89b4fa"
    readonly property color accentText: "#11111b"
    readonly property color green: "#a6e3a1"
    readonly property color warning: "#f9e2af"
    readonly property color urgent: "#f38ba8"
    readonly property color lavender: "#b4befe"
    readonly property color mauve: "#cba6f7"

    // Typography
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontXs: 10
    readonly property int fontSm: 11
    readonly property int fontMd: 12
    readonly property int fontLg: 14
    readonly property int fontXl: 16
    readonly property int iconSm: 13
    readonly property int iconMd: 16
    readonly property int iconLg: 20

    // Caelestia-inspired geometry
    readonly property int barHeight: 38
    readonly property int frameThickness: 5
    readonly property int frameInnerRadius: 12
    readonly property int radiusSm: 8
    readonly property int radiusMd: 12
    readonly property int radiusLg: 16
    readonly property int radiusMorph: 22
    readonly property int radiusPill: 999
    readonly property int filletRadius: 28
    readonly property color morphBorder: "#7789b4fa"
    readonly property color morphBorderUrgent: "#aaf38ba8"

    // Spacing
    readonly property int padXs: 4
    readonly property int padSm: 8
    readonly property int padMd: 12
    readonly property int padLg: 16

    // Animation timings
    readonly property int animFast: 120
    readonly property int animNormal: 180
    readonly property int animSlow: 240
    readonly property int animMorph: 460
    readonly property int animMorphClose: 300
    readonly property var morphCurve: [0.2, 0.9, 0.22, 1.0, 1.0, 1.0]
}
