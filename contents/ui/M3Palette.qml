import QtQuick

// Material 3 Expressive tonal palette generated from a seed hue (0..1) + light/dark mode.
// "textOn*" not "on*": an on<Name> property next to an existing <name> property is parsed as a handler and stays black.
QtObject {
    id: palette

    property real seedHue: 0.75
    property bool isDark: true

    readonly property real tertiaryHue: (seedHue + 0.1667) % 1.0

    readonly property var swatches: [
        { name: "Rose",      hue: 0.96, preview: "#E85D75" },
        { name: "Tangerine", hue: 0.05, preview: "#E67347" },
        { name: "Amber",     hue: 0.11, preview: "#D99B26" },
        { name: "Matcha",    hue: 0.34, preview: "#5FA352" },
        { name: "Teal",      hue: 0.49, preview: "#2A9D8F" },
        { name: "Cobalt",    hue: 0.61, preview: "#4A7CF7" },
        { name: "Violet",    hue: 0.75, preview: "#8C63E6" },
        { name: "Berry",     hue: 0.87, preview: "#C955B0" }
    ]

    // Surface hierarchy (M3 tonal elevation tinted subtly by seed hue)
    readonly property color surfaceContainer: isDark
        ? Qt.hsla(seedHue, 0.14, 0.13, 0.94)
        : Qt.hsla(seedHue, 0.22, 0.94, 0.95)

    readonly property color surfaceContainerLow: isDark
        ? Qt.hsla(seedHue, 0.12, 0.10, 0.90)
        : Qt.hsla(seedHue, 0.18, 0.97, 0.92)

    readonly property color surfaceContainerHigh: isDark
        ? Qt.hsla(seedHue, 0.16, 0.18, 1.0)
        : Qt.hsla(seedHue, 0.28, 0.90, 1.0)

    readonly property color surfaceContainerHighest: isDark
        ? Qt.hsla(seedHue, 0.18, 0.22, 1.0)
        : Qt.hsla(seedHue, 0.28, 0.86, 1.0)

    // Primary expressive accent (darker L in yellow-green-cyan range for WCAG AA contrast with white in light mode)
    readonly property color primary: isDark
        ? Qt.hsla(seedHue, 0.78, 0.78, 1.0)
        : Qt.hsla(seedHue, 0.68, (seedHue >= 0.08 && seedHue <= 0.55) ? 0.30 : 0.42, 1.0)

    readonly property color textOnPrimary: isDark
        ? Qt.hsla(seedHue, 0.65, 0.15, 1.0)
        : "#FFFFFF"

    readonly property color primaryContainer: isDark
        ? Qt.hsla(seedHue, 0.50, 0.28, 1.0)
        : Qt.hsla(seedHue, 0.85, 0.88, 1.0)

    readonly property color textOnPrimaryContainer: isDark
        ? Qt.hsla(seedHue, 0.85, 0.92, 1.0)
        : Qt.hsla(seedHue, 0.75, 0.18, 1.0)

    // Secondary container (used for pills & badges)
    readonly property color secondaryContainer: isDark
        ? Qt.hsla(seedHue, 0.28, 0.25, 1.0)
        : Qt.hsla(seedHue, 0.40, 0.86, 1.0)

    readonly property color textOnSecondaryContainer: isDark
        ? Qt.hsla(seedHue, 0.45, 0.90, 1.0)
        : Qt.hsla(seedHue, 0.45, 0.20, 1.0)

    // Tertiary analogous accent (used for RAM visualization)
    readonly property color tertiary: isDark
        ? Qt.hsla(tertiaryHue, 0.78, 0.78, 1.0)
        : Qt.hsla(tertiaryHue, 0.68, (tertiaryHue >= 0.08 && tertiaryHue <= 0.55) ? 0.30 : 0.42, 1.0)

    readonly property color textOnTertiary: isDark
        ? Qt.hsla(tertiaryHue, 0.65, 0.15, 1.0)
        : "#FFFFFF"

    readonly property color tertiaryContainer: isDark
        ? Qt.hsla(tertiaryHue, 0.50, 0.28, 1.0)
        : Qt.hsla(tertiaryHue, 0.85, 0.88, 1.0)

    readonly property color textOnTertiaryContainer: isDark
        ? Qt.hsla(tertiaryHue, 0.85, 0.92, 1.0)
        : Qt.hsla(tertiaryHue, 0.75, 0.18, 1.0)

    // Semantic error tokens (destructive confirmation & failure feedback)
    readonly property color error: isDark ? "#FFB4AB" : "#BA1A1A"
    readonly property color textOnError: isDark ? "#690005" : "#FFFFFF"
    readonly property color errorContainer: isDark ? "#93000A" : "#FFDAD6"
    readonly property color textOnErrorContainer: isDark ? "#FFDAD6" : "#410002"

    // Text & borders
    readonly property color textOnSurface: isDark
        ? Qt.hsla(seedHue, 0.12, 0.93, 1.0)
        : Qt.hsla(seedHue, 0.16, 0.12, 1.0)

    readonly property color textOnSurfaceVariant: isDark
        ? Qt.hsla(seedHue, 0.12, 0.70, 1.0)
        : Qt.hsla(seedHue, 0.14, 0.36, 1.0)

    readonly property color outline: isDark
        ? Qt.hsla(seedHue, 0.14, 0.56, 1.0)
        : Qt.hsla(seedHue, 0.14, 0.48, 1.0)

    readonly property color outlineVariant: isDark
        ? Qt.hsla(seedHue, 0.14, 0.28, 1.0)
        : Qt.hsla(seedHue, 0.20, 0.78, 1.0)
}
