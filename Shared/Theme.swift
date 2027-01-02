import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    // MARK: - 全局唯一设计 token（环境光版 2027-01-02，手机 / 手表共用）

    static let xdBg = Color(hex: 0x0A0C0B)        // 带绿偏的深灰黑，不是纯黑
    static let xdCard = Color(hex: 0x141416)      // 卡片底层
    static let xdLine = Color.white.opacity(0.07) // 卡片描边
    static let xdText = Color(hex: 0xF5F5F7)      // 主文字
    static let xdSub = Color(hex: 0x9A9AA0)       // 次文字
    static let xdText3 = Color(hex: 0x6C6C72)     // 标签文字
    static let xdGreen = Color(hex: 0x24B868)     // 全屏唯一高饱和强调色
    static let xdWarn = Color(hex: 0xF5A524)      // 仅在心率越界时出现
    static let xdDanger = Color(hex: 0xFD433A)    // 仅在严重越界时出现

    // 环境光用色（只作背景光，不作为 UI 强调色）
    static let xdGlowGreen = Color(hex: 0x24B868)
    static let xdGlowCyan = Color(hex: 0x5BC6DE)

    // 兼容旧页面的既有别名（新页面不再使用）
    static let xdCard2 = Color(hex: 0x141416)
    static let xdRed = Color(hex: 0xFD433A)
    static let xdRedLite = Color(hex: 0xFF7A6E)
    static let xdAmber = Color(hex: 0xF5A524)
    static let xdBlue = Color(hex: 0x5BC6DE)
    static let xdBlueHi = Color(hex: 0xD6F6FF)
    static let xdBlueDeep = Color(hex: 0x1C6E8E)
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

// MARK: - 环境光（冷调版：底色 + 四层径向光 + 三颗虚焦光斑）

/// 椭圆径向光：以 center 为光心，水平半径 radiusX × 宽，垂直半径 radiusY × 高
private struct AmbientRadialGlow: View {
    let center: UnitPoint
    let radiusX: CGFloat
    let radiusY: CGFloat
    let color: Color
    let fadeAt: CGFloat

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let rx = max(1, w * radiusX)
            let ry = max(1, h * radiusY)
            Circle()
                .fill(RadialGradient(gradient: Gradient(stops: [
                    .init(color: color, location: 0),
                    .init(color: color.opacity(0.45), location: fadeAt * 0.5),
                    .init(color: color.opacity(0), location: fadeAt),
                    .init(color: .clear, location: 1)
                ]), center: .center, startRadius: 0, endRadius: rx))
                .frame(width: rx * 2, height: rx * 2)
                .scaleEffect(x: 1, y: ry / rx, anchor: .center)
                .position(x: w * center.x, y: h * center.y)
        }
        .allowsHitTesting(false)
    }
}

/// 三颗虚焦光斑：blur(30px) + screen 混合，让背景有真实虚化光源感
/// 光心全部避开状态栏，最亮点落在模型胸口一带
struct AmbientBokeh: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let s = min(w, h) / 390
            ZStack {
                Circle()
                    .fill(Color.xdGlowCyan.opacity(0.18))
                    .frame(width: 240 * s, height: 240 * s)
                    .position(x: w * 0.06, y: h * 0.62)
                Circle()
                    .fill(Color.xdGlowGreen.opacity(0.20))
                    .frame(width: 300 * s, height: 300 * s)
                    .position(x: w * 0.80, y: h * 0.32)
                Circle()
                    .fill(Color.xdGlowGreen.opacity(0.12))
                    .frame(width: 160 * s, height: 160 * s)
                    .position(x: w * 0.46, y: h * 0.48)
            }
            .blur(radius: 30 * s)
            .blendMode(.screen)
        }
        .allowsHitTesting(false)
    }
}

/// 全局底层环境光：ZStack 顺序 AmbientLight → MannequinPlayerView（透明底）→ 文字 / 卡片
struct AmbientLightView: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x0B0F0D), Color(hex: 0x0A0D0C), .xdBg],
                           startPoint: .top, endPoint: .bottom)
            // 主光：从 .36 压到 .22，起点下移到模型胸口，状态栏不再有实绿横条
            AmbientRadialGlow(center: UnitPoint(x: 0.70, y: 0.28), radiusX: 0.92, radiusY: 0.56,
                              color: .xdGlowGreen.opacity(0.22), fadeAt: 0.64)
            // 副光：左下青调补光，做冷暖过渡但不成为彩色渐变
            AmbientRadialGlow(center: UnitPoint(x: 0.06, y: 0.62), radiusX: 0.78, radiusY: 0.54,
                              color: .xdGlowCyan.opacity(0.16), fadeAt: 0.66)
            // 补光：托住模型轮廓
            AmbientRadialGlow(center: UnitPoint(x: 0.50, y: 0.30), radiusX: 0.68, radiusY: 0.44,
                              color: .xdGlowGreen.opacity(0.14), fadeAt: 0.68)
            // 底部反光，托住卡片
            AmbientRadialGlow(center: UnitPoint(x: 0.46, y: 1.16), radiusX: 1.20, radiusY: 0.86,
                              color: .xdGlowGreen.opacity(0.14), fadeAt: 0.72)
            AmbientBokeh()
        }
        .ignoresSafeArea()
    }
}

/// 真玻璃卡片：rgba(255,255,255,.07) + blur(26) + 1px rgba(255,255,255,.11)
struct GlassCardModifier: ViewModifier {
    var radius: CGFloat = 26
    var tint: CGFloat = 0.07

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.white.opacity(tint))
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Color.white.opacity(0.11), lineWidth: 1)
            )
    }
}

extension View {
    func glassCard(radius: CGFloat = 26, tint: CGFloat = 0.07) -> some View {
        modifier(GlassCardModifier(radius: radius, tint: tint))
    }
}

enum XDTheme {
    static let background = AmbientLightView()

    /// 呼吸界面专用：深绿黑径向底（让光点与散光突出）
    static let breathBackground = RadialGradient(
        colors: [Color(hex: 0x0A1620), Color(hex: 0x060C12), Color(hex: 0x030508)],
        center: UnitPoint(x: 0.5, y: 0.32), startRadius: 8, endRadius: 520)

    static func zoneColor(_ zone: Int) -> Color {
        switch zone {
        case 1: return .xdBlue
        case 2: return .xdBlueHi.opacity(0.92)
        case 3: return .xdWarn
        case 4: return .xdRedLite
        case 5: return .xdDanger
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
