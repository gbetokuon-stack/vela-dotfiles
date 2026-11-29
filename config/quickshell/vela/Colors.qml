pragma Singleton
import QtQuick

QtObject {
    // Recoded to Linear-inspired design tokens (not Material You / not AI-pastel)
    readonly property color background: "#08090a"
    readonly property color surface: "#0f1011"
    readonly property color surfaceDim: "#08090a"
    readonly property color surfaceBright: "#28282c"

    readonly property color surfaceContainerLowest: "#010102"
    readonly property color surfaceContainerLow: "#0f1011"
    readonly property color surfaceContainer: "#191a1b"
    readonly property color surfaceContainerHigh: "#28282c"
    readonly property color surfaceContainerHighest: "#34343a"

    readonly property color m3onBackground: "#f7f8f8"
    readonly property color m3onSurface: "#f7f8f8"
    readonly property color m3onSurfaceVariant: "#d0d6e0"

    readonly property color primary: "#7170ff"
    readonly property color m3onPrimary: "#ffffff"
    readonly property color primaryContainer: "#5e6ad2"
    readonly property color m3onPrimaryContainer: "#ffffff"

    readonly property color secondary: "#d0d6e0"
    readonly property color m3onSecondary: "#08090a"
    readonly property color secondaryContainer: "#28282c"
    readonly property color m3onSecondaryContainer: "#f7f8f8"

    readonly property color tertiary: "#8a8f98"
    readonly property color m3onTertiary: "#08090a"
    readonly property color tertiaryContainer: "#62666d"
    readonly property color m3onTertiaryContainer: "#f7f8f8"

    readonly property color error: "#ff6b6b"
    readonly property color m3onError: "#ffffff"
    readonly property color errorContainer: "#93000a"

    readonly property color success: "#10b981"

    readonly property color outline: "#34343a"
    readonly property color outlineVariant: "#23252a"

    readonly property bool isLight: false
    readonly property bool isMono: true

    // Derived accent helpers
    readonly property color accentSoft: Qt.rgba(primary.r, primary.g, primary.b, 0.12)
    readonly property color accentMedium: Qt.rgba(primary.r, primary.g, primary.b, 0.24)
    readonly property color accentBorder: Qt.rgba(primary.r, primary.g, primary.b, 0.40)
    readonly property color tertiarySoft: Qt.rgba(tertiary.r, tertiary.g, tertiary.b, 0.12)
    readonly property color tertiaryBorder: Qt.rgba(tertiary.r, tertiary.g, tertiary.b, 0.30)

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a)
    }

    function mix(c1, c2, t) {
        return Qt.rgba(
            c1.r + (c2.r - c1.r) * t,
            c1.g + (c2.g - c1.g) * t,
            c1.b + (c2.b - c1.b) * t,
            c1.a + (c2.a - c1.a) * t
        )
    }

    // Linear-style: subtle luminance stacking, no heavy glassmorphism
    readonly property color glassDeep: Qt.rgba(0.098, 0.102, 0.106, 0.86)
    readonly property color glassPanel: Qt.rgba(0.098, 0.102, 0.106, 0.82)
    readonly property color glassCard: Qt.rgba(0.157, 0.157, 0.173, 0.70)
    readonly property color glassCardHover: Qt.rgba(0.18, 0.18, 0.20, 0.80)
    readonly property color glassElevated: Qt.rgba(0.12, 0.12, 0.14, 0.92)
    readonly property color glassBorder: Qt.rgba(0.443, 0.439, 1.0, 0.24)
    readonly property color glassBorderSubtle: Qt.rgba(1.0, 1.0, 1.0, 0.08)
    readonly property color glassHighlight: Qt.rgba(1.0, 1.0, 1.0, 0.05)
    readonly property color glassHighlightStrong: Qt.rgba(1.0, 1.0, 1.0, 0.10)

    readonly property color surfaceSheen: Qt.rgba(1.0, 1.0, 1.0, 0.06)
    readonly property color specularTop: Qt.rgba(1.0, 1.0, 1.0, 0.18)
    readonly property color shadowHeavy: Qt.rgba(0.0, 0.0, 0.0, 0.55)
}