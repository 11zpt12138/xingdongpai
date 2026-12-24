import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    // 中性表面层级全部走 XDLevel 亮度阶梯（同一色温 R=G=B，只调亮度）
    static let xdBg = XDLevel.l0
    static let xdCard = XDLevel.l1
    static let xdCard2 = XDLevel.l1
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
    static let xdText = XDLevel.l4
    static let xdSub = XDLevel.secondaryText
}

/// 全 App 统一亮度阶梯：同一中性色温（R=G=B），只调亮度，不混偏蓝灰 / 偏暖灰。
/// 层级只靠亮度差区分，不靠颜色、阴影或描边。
/// CIE L*：L0 2.7 → L1 7.2 → L2 13.7 → L3 26.2 → L4 94.8
/// 相邻表面级差 4.5 / 6.5 / 12.5，肉眼可辨但不跳；L4 为图标与强调文字。
/// 图标（XDIcon，S85/L68）在 L1 卡片上的对比度 5.3:1 ~ 13.4:1，全 App 固定 ≥ 5.3:1。
enum XDLevel {
    static let l0 = Color(hex: 0x0A0A0A)              // 页面背景（最深）
    static let l1 = Color(hex: 0x161616)              // 卡片底色
    static let l2 = Color(hex: 0x232323)              // 卡片高亮 / 选中态 / 控件底
    static let l3 = Color(hex: 0x3E3E3E)              // 分割线、描边
    static let l4 = Color(hex: 0xF0F0F0)              // 图标与强调文字（最亮）
    static let secondaryText = l4.opacity(0.68)       // 次级文字，与 L4 同色温派生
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
    /// 页面背景统一为 L0，不使用偏色渐变
    static let background = Color.xdBg

    /// 呼吸界面同用 L0（光点与散光由 BreathTone 提供，不把整页染成冷蓝）
    static let breathBackground = Color.xdBg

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
