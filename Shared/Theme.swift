import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    // 与原型 FitnessRecord-Duo.html 同一套：近黑底 + 品牌红 + 青蓝呼吸色
    static let xdBg = Color(hex: 0x08070D)
    static let xdCard = Color(hex: 0x1B182D)
    static let xdCard2 = Color(hex: 0x141120)
    static let xdRed = Color(hex: 0xFD433A)
    static let xdRedLite = Color(hex: 0xFF7A6E)
    // 深酒红体系（Apple Watch 端使用，与主色同一色系；iPhone 端暂仍为 xdRed）
    static let xdWine = Color(hex: 0x8B1E2D)        // 酒红主强调
    static let xdWineHi = Color(hex: 0xC9404F)      // 高光酒红（暗底文字/图标）
    static let xdWineDeep = Color(hex: 0x3A0E16)    // 暗红酒底
    static let xdWineDeeper = Color(hex: 0x4A121C)  // 深一档暗红
    static let xdWineRed = Color(hex: 0xC0384B)     // 结束等危险操作
    static let xdAmber = Color(hex: 0xF5A524)
    static let xdBlue = Color(hex: 0x5BC6DE)       // 呼吸主青
    static let xdBlueHi = Color(hex: 0xD6F6FF)     // 高光青白
    static let xdBlueDeep = Color(hex: 0x1C6E8E)   // 深青
    static let xdGreen = Color(hex: 0x24B868)      // 开始锻炼（绿）
    static let xdText = Color(hex: 0xF5F3FA)
    static let xdSub = Color(hex: 0xB4AEC6)
}

/// 呼吸四阶段的配色（对应原型 --bc / --bc2 / --bc3 / --bcd / --bglow / --bsoft）
struct BreathTone {
    let main: Color
    let hi: Color
    let deep: Color
    let glow: Color
    let soft: Color

    static func of(_ kind: BreathPhase.Kind) -> BreathTone {
        switch kind {
        case .inhale:
            return BreathTone(main: Color(hex: 0x5BC6DE), hi: Color(hex: 0xD6F6FF), deep: Color(hex: 0x1C6E8E),
                              glow: Color(hex: 0x5BC6DE).opacity(0.34), soft: Color(hex: 0x78D8F0).opacity(0.14))
        case .hold:
            return BreathTone(main: Color(hex: 0x7FD8EC), hi: Color(hex: 0xE4FAFF), deep: Color(hex: 0x24809E),
                              glow: Color(hex: 0x7FD8EC).opacity(0.36), soft: Color(hex: 0x96E2F6).opacity(0.15))
        case .exhale:
            return BreathTone(main: Color(hex: 0x4FB8D8), hi: Color(hex: 0xCFF2FF), deep: Color(hex: 0x176883),
                              glow: Color(hex: 0x4FB8D8).opacity(0.30), soft: Color(hex: 0x6ED0EC).opacity(0.13))
        case .pause:
            return BreathTone(main: Color(hex: 0x3C96B2), hi: Color(hex: 0xB8E4F2), deep: Color(hex: 0x12546C),
                              glow: Color(hex: 0x3C96B2).opacity(0.22), soft: Color(hex: 0x60B4CE).opacity(0.10))
        }
    }
}

enum XDTheme {
    static let background = LinearGradient(colors: [.xdBg, Color(hex: 0x100E1B), .xdBg],
                                           startPoint: .top, endPoint: .bottom)

    /// 呼吸界面专用：近纯黑深蓝底（让光点与散光突出）
    static let breathBackground = RadialGradient(
        colors: [Color(hex: 0x0A1620), Color(hex: 0x060C12), Color(hex: 0x030508)],
        center: UnitPoint(x: 0.5, y: 0.32), startRadius: 8, endRadius: 520)

    static func zoneColor(_ zone: Int) -> Color {
        switch zone {
        case 1: return .xdBlue
        case 2: return .xdBlueHi.opacity(0.92)
        case 3: return .xdAmber
        case 4: return .xdRedLite
        case 5: return .xdRed
        default: return .xdSub
        }
    }

    static func zoneName(_ zone: Int) -> String {
        switch zone {
        case 1: return "Z1 热身"
        case 2: return "Z2 燃脂"
        case 3: return "Z3 有氧耐力"
        case 4: return "Z4 无氧阈值"
        case 5: return "Z5 极限"
        default: return "等待手表读数"
        }
    }
}
