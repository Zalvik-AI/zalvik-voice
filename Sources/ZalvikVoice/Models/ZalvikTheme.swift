import SwiftUI

/// Section 3 appearance mode: Dark, Light, or Automatic System detection.
enum ThemeMode: String, CaseIterable, Identifiable, Codable {
    case system = "Automatic (System)"
    case dark = "Dark"
    case light = "Light"

    var id: String { rawValue }
}

/// Consistent design tokens for typography, spacing, radii, borders, shadows, and animations.
enum ZalvikTokens {
    static let spacingXS: CGFloat = 4
    static let spacingSM: CGFloat = 8
    static let spacingMD: CGFloat = 12
    static let spacingLG: CGFloat = 16
    static let spacingXL: CGFloat = 24

    static let radiusSM: CGFloat = 8
    static let radiusMD: CGFloat = 10
    static let radiusLG: CGFloat = 14

    static let borderWidth: CGFloat = 1
    static let borderWidthFocused: CGFloat = 1.5

    static func quickAnimation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.16)
    }

    static func titleFont(scale: Double) -> Font {
        .system(size: round(22 * scale), weight: .semibold, design: .default)
    }

    static func sectionFont(scale: Double) -> Font {
        .system(size: round(15 * scale), weight: .semibold, design: .default)
    }

    static func bodyFont(scale: Double) -> Font {
        .system(size: round(13.5 * scale), weight: .regular, design: .default)
    }

    static func captionFont(scale: Double) -> Font {
        .system(size: round(11.5 * scale), weight: .medium, design: .default)
    }

    static func monoFont(scale: Double) -> Font {
        .system(size: round(12 * scale), weight: .medium, design: .monospaced)
    }
}

struct ThemePalette: Equatable {
    let mode: ThemeMode
    let systemIsDark: Bool
    let highContrast: Bool
    let reduceMotion: Bool
    let textScale: Double

    var isDark: Bool {
        switch mode {
        case .system: return systemIsDark
        case .dark: return true
        case .light: return false
        }
    }

    // Primary Background: Dark #0B1120 | Light #F8FAFC
    var canvas: Color {
        isDark ? Color(hex: 0x0B1120) : Color(hex: 0xF8FAFC)
    }

    // Secondary Background: Dark #111827 | Light #E2E8F0
    var secondaryBg: Color {
        isDark ? Color(hex: 0x111827) : Color(hex: 0xE2E8F0)
    }

    var sidebarBg: Color {
        secondaryBg
    }

    // Surface: Dark #162033 | Light #FFFFFF
    var surface: Color {
        isDark ? Color(hex: 0x162033) : Color(hex: 0xFFFFFF)
    }

    // Elevated Surface: Dark #1E293B | Light #E2E8F0 (or white tint in high contrast)
    var surfaceElevated: Color {
        isDark ? Color(hex: 0x1E293B) : Color(hex: 0xF1F5F9)
    }

    var inputBg: Color {
        isDark ? Color(hex: 0x111827) : Color(hex: 0xFFFFFF)
    }

    // Primary Brand Accent: Dark #2DD4BF | Light #0F766E
    var accent: Color {
        isDark ? Color(hex: 0x2DD4BF) : Color(hex: 0x0F766E)
    }

    // Secondary Accent: Dark #60A5FA | Light #2563EB
    var accentSecondary: Color {
        isDark ? Color(hex: 0x60A5FA) : Color(hex: 0x2563EB)
    }

    var accentForeground: Color {
        isDark ? Color(hex: 0x0B1120) : Color(hex: 0xFFFFFF)
    }

    // Primary Text: Dark #F1F5F9 | Light #0F172A
    var textPrimary: Color {
        isDark ? Color(hex: 0xF1F5F9) : Color(hex: 0x0F172A)
    }

    // Secondary Text: Dark #94A3B8 | Light #475569
    var textSecondary: Color {
        if highContrast {
            return isDark ? Color(hex: 0xCBD5E1) : Color(hex: 0x334155)
        }
        return isDark ? Color(hex: 0x94A3B8) : Color(hex: 0x475569)
    }

    var textMuted: Color {
        textSecondary.opacity(0.85)
    }

    // Border: Dark #334155 | Light #CBD5E1
    var border: Color {
        if highContrast {
            return isDark ? Color(hex: 0x64748B) : Color(hex: 0x64748B)
        }
        return isDark ? Color(hex: 0x334155) : Color(hex: 0xCBD5E1)
    }

    // Semantic Status Colors
    var success: Color {
        isDark ? Color(hex: 0x22C55E) : Color(hex: 0x15803D)
    }

    var warning: Color {
        isDark ? Color(hex: 0xF59E0B) : Color(hex: 0xB45309)
    }

    var error: Color {
        isDark ? Color(hex: 0xEF4444) : Color(hex: 0xB91C1C)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

private struct ZalvikThemeKey: EnvironmentKey {
    static let defaultValue = ThemePalette(
        mode: .system,
        systemIsDark: true,
        highContrast: false,
        reduceMotion: false,
        textScale: 1.0
    )
}

extension EnvironmentValues {
    var zalvikTheme: ThemePalette {
        get { self[ZalvikThemeKey.self] }
        set { self[ZalvikThemeKey.self] = newValue }
    }
}
