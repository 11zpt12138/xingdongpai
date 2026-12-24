import SwiftUI

/// 训练页统一图标语言（iPhone + Apple Watch 共用，只用于图标，不改文字/布局/交互）
/// 1) 所有功能图标 HSL 的 S 与 L 拉到同一档（S 85% / L 68%），只靠色相区分功能；
/// 2) 纯色 0.95 + 极轻柔光，禁用渐变、霓虹外发光、多层描边；
/// 3) SF Symbols 细描边（medium ≈ 2pt），统一「圆角方形容器 + 单一符号」的图标语法。
enum XDIcon {
    static let saturation: Double = 0.85
    static let lightness: Double = 0.68
    static let opacity: Double = 0.95
    static let weight: Font.Weight = .medium

    // 功能色（同一亮度/饱和度，仅色相不同）
    static let heart = Color.xdHue(354)       // 心率：珊瑚红
    static let intensity = Color.xdHue(38)    // 强度 / 热量：琥珀
    static let warmup = Color.xdHue(146)      // 热身 / 恢复：青绿
    static let timer = Color.xdHue(176)       // 计时：青
    static let cardio = Color.xdHue(200)      // 有氧：湖蓝
    static let strength = Color.xdHue(272)    // 力量：紫罗兰
    static let sets = Color.xdHue(322)        // 组数 / 次数：玫粉

    /// 部位色：胸 / 背 / 肩 / 臂 / 腿 / 臀 / 核心 / 有氧
    static func bodyPart(_ group: String) -> Color {
        switch group {
        case "胸": return Color.xdHue(12)
        case "背": return Color.xdHue(214)
        case "肩": return Color.xdHue(278)
        case "臂": return Color.xdHue(44)
        case "腿": return Color.xdHue(150)
        case "臀": return Color.xdHue(326)
        case "核心": return Color.xdHue(182)
        case "有氧": return Color.xdHue(204)
        default: return strength
        }
    }

    /// 训练阶段色：新手 / 进阶 / 高级
    static func level(_ name: String) -> Color {
        switch name {
        case "新手": return warmup
        case "进阶": return intensity
        case "高级": return heart
        default: return strength
        }
    }

    /// 有氧方式色：跑步 / 爬坡走 / 单车 / 划船机
    static func cardioKind(_ kind: String) -> Color {
        switch kind {
        case "跑步": return heart
        case "爬坡走": return intensity
        case "单车": return cardio
        case "划船机": return timer
        default: return cardio
        }
    }

    /// 拉伸部位映射到部位色
    static func stretchPart(_ part: String) -> Color {
        if part.contains("胸") { return bodyPart("胸") }
        if part.contains("背") { return bodyPart("背") }
        if part.contains("肩") || part.contains("颈") { return bodyPart("肩") }
        if part.contains("臀") { return bodyPart("臀") }
        if part.contains("腿") || part.contains("小腿") { return bodyPart("腿") }
        return bodyPart("核心")
    }
}

extension Color {
    /// HSL → Color，默认使用图标统一档位（S 85% / L 68%）
    static func xdHue(_ hue: Double,
                      saturation: Double = XDIcon.saturation,
                      lightness: Double = XDIcon.lightness) -> Color {
        let h = ((hue.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
        let c = (1 - abs(2 * lightness - 1)) * saturation
        let x = c * (1 - abs((h / 60).truncatingRemainder(dividingBy: 2) - 1))
        let m = lightness - c / 2
        let rgb: (Double, Double, Double)
        if h < 60 {
            rgb = (c, x, 0)
        } else if h < 120 {
            rgb = (x, c, 0)
        } else if h < 180 {
            rgb = (0, c, x)
        } else if h < 240 {
            rgb = (0, x, c)
        } else if h < 300 {
            rgb = (x, 0, c)
        } else {
            rgb = (c, 0, x)
        }
        return Color(.sRGB, red: rgb.0 + m, green: rgb.1 + m, blue: rgb.2 + m, opacity: 1)
    }
}

extension View {
    /// 统一图标笔画与材质：细描边（medium）、单色 0.95、纯色 + 极轻柔光
    func xdIcon(_ color: Color, size: CGFloat) -> some View {
        self
            .font(.system(size: size, weight: XDIcon.weight))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(color.opacity(XDIcon.opacity))
            .shadow(color: color.opacity(0.18), radius: 2.5, x: 0, y: 0)
    }

    /// 「圆角方形容器 + 单一符号」图标语法：只提供容器材质，不改变外部尺寸
    func xdIconTile(_ color: Color, side: CGFloat, radius: CGFloat? = nil) -> some View {
        self
            .frame(width: side, height: side)
            .background(
                RoundedRectangle(cornerRadius: radius ?? side * 0.28, style: .continuous)
                    .fill(color.opacity(0.14))
            )
    }
}
