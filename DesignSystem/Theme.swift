import SwiftUI

public enum AppColorTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "System"
    case dark = "Dark"
    case light = "Light"

    public var id: String { rawValue }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

/// StormScope flagship meteorological workstation design system.
public enum StormTheme {
    // Core Brand & Atmospheric Accents
    public static let accentBlue = Color(hex: "#38BDF8")
    public static let accentCyan = Color(hex: "#22D3EE")
    public static let accentIndigo = Color(hex: "#6366F1")
    public static let accentEmerald = Color(hex: "#10B981")
    public static let accentAmber = Color(hex: "#F59E0B")
    public static let accentOrange = Color(hex: "#F97316")
    public static let accentCrimson = Color(hex: "#EF4444")
    public static let accentViolet = Color(hex: "#A855F7")

    // Semantic Status Colors
    public static func color(for origin: DataSourceOrigin) -> Color {
        switch origin {
        case .live: return accentEmerald
        case .cached: return accentAmber
        case .estimated: return accentCyan
        case .unavailable: return accentCrimson
        case .offlineBundle: return accentBlue
        }
    }

    public static func color(for severity: AlertSeverity) -> Color {
        switch severity {
        case .extreme: return Color(hex: "#DC2626")
        case .severe: return Color(hex: "#F97316")
        case .moderate: return Color(hex: "#EAB308")
        case .minor: return Color(hex: "#38BDF8")
        case .unknown: return Color(hex: "#94A3B8")
        }
    }

    public static func backgroundGradient(for scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [
                    Color(hex: "#060D1A"),
                    Color(hex: "#0B1628"),
                    Color(hex: "#0F1D32")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                colors: [
                    Color(hex: "#EBF3FA"),
                    Color(hex: "#F4F8FC"),
                    Color(hex: "#E2ECF5")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    public static func cardFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: "#111F36").opacity(0.76) : Color.white.opacity(0.84)
    }

    public static func cardBorder(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.11) : Color(hex: "#0F172A").opacity(0.08)
    }

    public static func primaryText(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: "#F1F5F9") : Color(hex: "#0F172A")
    }

    public static func secondaryText(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: "#94A3B8") : Color(hex: "#475569")
    }

    public static func subtleFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.06) : Color(hex: "#0F172A").opacity(0.05)
    }

    // Spacing
    public static let cardCornerRadius: CGFloat = 18
    public static let chipCornerRadius: CGFloat = 10
    public static let horizontalPadding: CGFloat = 16
    public static let sectionSpacing: CGFloat = 14
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 56, 189, 248)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
