import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    static let xdBg = Color(hex: 0x0B0710)
    static let xdCard = Color(hex: 0x17101B)
    static let xdCard2 = Color(hex: 0x231520)
    static let xdRed = Color(hex: 0xE11D2E)
    static let xdAmber = Color(hex: 0xF5A524)
    static let xdIndigo = Color(hex: 0x5B6CFF)
    static let xdMist = Color(hex: 0x9B7BE8)
    static let xdText = Color(hex: 0xF7EDF2)
    static let xdSub = Color(hex: 0xA798A6)
}

enum XDTheme {
    static let background = LinearGradient(colors: [.xdBg, Color(hex: 0x1A0A12), .xdBg],
                                           startPoint: .top, endPoint: .bottom)

    static func breathGradient(_ kind: BreathPhase.Kind) -> LinearGradient {
        switch kind {
        case .inhale:
            return LinearGradient(colors: [.xdRed, .xdAmber], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .hold:
            return LinearGradient(colors: [.xdAmber, .xdMist], startPoint: .top, endPoint: .bottom)
        case .exhale:
            return LinearGradient(colors: [.xdIndigo, .xdMist], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .pause:
            return LinearGradient(colors: [Color(hex: 0x4A3A46), .xdCard2], startPoint: .top, endPoint: .bottom)
        }
    }

    static func zoneColor(_ zone: Int) -> Color {
        switch zone {
        case 1: return .xdIndigo
        case 2: return .xdMist
        case 3: return .xdAmber
        case 4: return .xdRed
        default: return Color(hex: 0xFF3B3B)
        }
    }
}
