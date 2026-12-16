import SwiftUI

public enum GenesisThemeID: String, CaseIterable, Codable, Sendable, Identifiable {
    case crimson
    case midnight
    case tide
    case daylight
    case newsprint

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .crimson: "Crimson"
        case .midnight: "Midnight"
        case .tide: "Tide"
        case .daylight: "Daylight"
        case .newsprint: "Paper"
        }
    }

    public var subtitle: String {
        switch self {
        case .crimson: "OLED black & rose crimson"
        case .midnight: "Obsidian & electric indigo"
        case .tide: "Abyssal teal & seafoam"
        case .daylight: "Frosted gallery white"
        case .newsprint: "Warm paper & indigo nib"
        }
    }

    public var palette: GenesisPalette {
        switch self {
        case .crimson:
            GenesisPalette(
                canvas: Color(hex: "#000000"),
                surface: Color(hex: "#131316"),
                surface2: Color(hex: "#1E1E24"),
                surface3: Color(hex: "#282830"),
                text: Color(hex: "#F5F5F7"),
                textMuted: Color(hex: "#A1A1AA"),
                textSubtle: Color(hex: "#8A8A93"),
                action: Color(hex: "#D93648"),
                onAction: Color(hex: "#FFFFFF"),
                actionText: Color(hex: "#FF6473"),
                actionSoft: Color(hex: "#D93648").opacity(0.18),
                rim: Color.white.opacity(0.16),
                cardRim: Color.white.opacity(0.06),
                isDark: true
            )
        case .midnight:
            GenesisPalette(
                canvas: Color(hex: "#0B0C10"),
                surface: Color(hex: "#15171E"),
                surface2: Color(hex: "#202430"),
                surface3: Color(hex: "#2B3040"),
                text: Color(hex: "#F3F4F8"),
                textMuted: Color(hex: "#9FA6B8"),
                textSubtle: Color(hex: "#868EA3"),
                action: Color(hex: "#5865F2"),
                onAction: Color(hex: "#FFFFFF"),
                actionText: Color(hex: "#8B95FF"),
                actionSoft: Color(hex: "#5865F2").opacity(0.20),
                rim: Color.white.opacity(0.15),
                cardRim: Color.white.opacity(0.06),
                isDark: true
            )
        case .tide:
            GenesisPalette(
                canvas: Color(hex: "#061012"),
                surface: Color(hex: "#101D20"),
                surface2: Color(hex: "#182B30"),
                surface3: Color(hex: "#213940"),
                text: Color(hex: "#ECF5F4"),
                textMuted: Color(hex: "#98B0AE"),
                textSubtle: Color(hex: "#7F9997"),
                action: Color(hex: "#2DD4BF"),
                onAction: Color(hex: "#04221E"),
                actionText: Color(hex: "#4EEADF"),
                actionSoft: Color(hex: "#2DD4BF").opacity(0.18),
                rim: Color.white.opacity(0.15),
                cardRim: Color.white.opacity(0.06),
                isDark: true
            )
        case .daylight:
            GenesisPalette(
                canvas: Color(hex: "#F2F2F7"),
                surface: Color(hex: "#FFFFFF"),
                surface2: Color(hex: "#E6E6EE"),
                surface3: Color(hex: "#DADAE5"),
                text: Color(hex: "#141417"),
                textMuted: Color(hex: "#575761"),
                textSubtle: Color(hex: "#6C6C78"),
                action: Color(hex: "#C92639"),
                onAction: Color(hex: "#FFFFFF"),
                actionText: Color(hex: "#BE2234"),
                actionSoft: Color(hex: "#C92639").opacity(0.12),
                rim: Color(hex: "#141417").opacity(0.10),
                cardRim: Color(hex: "#141417").opacity(0.06),
                isDark: false
            )
        case .newsprint:
            GenesisPalette(
                canvas: Color(hex: "#EFE8D8"),
                surface: Color(hex: "#FAF5E8"),
                surface2: Color(hex: "#EAE1CD"),
                surface3: Color(hex: "#DDD2BA"),
                text: Color(hex: "#231F1A"),
                textMuted: Color(hex: "#595044"),
                textSubtle: Color(hex: "#6C6254"),
                action: Color(hex: "#2B4C7E"),
                onAction: Color(hex: "#FCF9F2"),
                actionText: Color(hex: "#2B4C7E"),
                actionSoft: Color(hex: "#2B4C7E").opacity(0.14),
                rim: Color(hex: "#231F1A").opacity(0.12),
                cardRim: Color(hex: "#231F1A").opacity(0.08),
                isDark: false
            )
        }
    }
}

public struct GenesisPalette: Sendable {
    public let canvas: Color
    public let surface: Color
    public let surface2: Color
    public let surface3: Color
    public let text: Color
    public let textMuted: Color
    public let textSubtle: Color
    public let action: Color
    public let onAction: Color
    public let actionText: Color
    public let actionSoft: Color
    public let rim: Color
    public let cardRim: Color
    public let isDark: Bool

    public var colorScheme: ColorScheme { isDark ? .dark : .light }

    public func heatColor(level: Int) -> Color {
        switch level {
        case 0: return surface2
        case 1: return action.opacity(0.32)
        case 2: return action.opacity(0.56)
        case 3: return action.opacity(0.80)
        default: return actionText
        }
    }
}

public enum GenesisRadius {
    public static let cell: CGFloat = 3.5
    public static let cover: CGFloat = 12
    public static let button: CGFloat = 14
    public static let bento: CGFloat = 24
    public static let sheet: CGFloat = 28
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (217, 54, 72)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

public extension View {
    func genesisThemedSheet(palette p: GenesisPalette) -> some View {
        self
            .tint(p.action)
            .preferredColorScheme(p.colorScheme)
            .background(p.canvas.ignoresSafeArea())
    }

    func genesisThemedList(palette p: GenesisPalette) -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(p.canvas.ignoresSafeArea())
            .listRowBackground(p.surface)
            .tint(p.action)
            .preferredColorScheme(p.colorScheme)
    }
}
