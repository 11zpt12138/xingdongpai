import SwiftUI

/// 苹果正念式呼吸光效：没有实心球、没有明显光圈。
/// 只有「中心亮白光点 + 一点散光」+ 极淡的弥散光晕（aura 缓慢呼吸）。
/// 四阶段颜色取自 BreathTone（青蓝四色），scale 由 BreathEngine.orbScale 按缓入缓出曲线驱动。
struct BreathOrbView: View {
    let tone: BreathTone
    let label: String
    let seconds: Int
    let scale: CGFloat
    var size: CGFloat = 252

    @State private var pulse = false

    var body: some View {
        ZStack {
            aura
            spark
            core
        }
        .frame(width: size, height: size)
        .onAppear { pulse = true }
    }

    // MARK: - 弥散光晕（低透明、偏椭圆、缓慢起伏；不是光圈）

    private var aura: some View {
        ZStack {
            // 左上高光青白
            RadialGradient(colors: [tone.hi.opacity(0.30), .clear],
                           center: UnitPoint(x: 0.40, y: 0.34),
                           startRadius: 0, endRadius: size * 0.50)
            // 右下主青弥散
            RadialGradient(colors: [tone.main.opacity(0.42), .clear],
                           center: UnitPoint(x: 0.64, y: 0.67),
                           startRadius: 0, endRadius: size * 0.52)
            // 底部柔光（--bsoft）
            RadialGradient(colors: [tone.soft, .clear],
                           center: UnitPoint(x: 0.5, y: 0.6),
                           startRadius: 0, endRadius: size * 0.46)
        }
        .frame(width: size * 1.46, height: size * 1.46)
        .blur(radius: size * 0.15)
        .scaleEffect(pulse ? 1.045 : 1.0)
        .opacity(pulse ? 0.78 : 0.56)
        .animation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true), value: pulse)
        .allowsHitTesting(false)
    }

    // MARK: - 中心光点 + 散光（吸气亮白光点；呼气/停顿同款只是更沉、更青）

    private var spark: some View {
        ZStack {
            // 中心亮白光点
            RadialGradient(colors: [Color.white.opacity(0.97), Color(hex: 0xE8F9FF).opacity(0.60), .clear],
                           center: UnitPoint(x: 0.47, y: 0.44),
                           startRadius: 0, endRadius: size * 0.30)
            // 右下 青蓝散光
            RadialGradient(colors: [Color(hex: 0x7AD0F2).opacity(0.38), .clear],
                           center: UnitPoint(x: 0.62, y: 0.60),
                           startRadius: 0, endRadius: size * 0.32)
            // 左下 青绿散光
            RadialGradient(colors: [Color(hex: 0x98E8D8).opacity(0.28), .clear],
                           center: UnitPoint(x: 0.35, y: 0.66),
                           startRadius: 0, endRadius: size * 0.30)
            // 右上 暖橙散光
            RadialGradient(colors: [Color(hex: 0xFFC698).opacity(0.26), .clear],
                           center: UnitPoint(x: 0.63, y: 0.36),
                           startRadius: 0, endRadius: size * 0.28)
            // 左上 淡紫散光
            RadialGradient(colors: [Color(hex: 0xB6ACFF).opacity(0.24), .clear],
                           center: UnitPoint(x: 0.33, y: 0.40),
                           startRadius: 0, endRadius: size * 0.30)
            // 阶段主色叠加，让四阶段有可辨的色差
            RadialGradient(colors: [tone.main.opacity(0.24), .clear],
                           center: UnitPoint(x: 0.5, y: 0.5),
                           startRadius: 0, endRadius: size * 0.40)
        }
        .frame(width: size * 0.94, height: size * 0.94)
        .blur(radius: max(2, size * 0.018))
        .scaleEffect(scale)
        .allowsHitTesting(false)
    }

    // MARK: - 阶段文字（跟着光点一起缓慢缩放）

    private var core: some View {
        VStack(spacing: size * 0.006) {
            Text(label)
                .font(.system(size: size * 0.123, weight: .heavy, design: .rounded))
                .tracking(size * 0.012)
            HStack(alignment: .firstTextBaseline, spacing: max(1, size * 0.004)) {
                Text("\(seconds)")
                    .font(.system(size: size * 0.127, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                Text("s")
                    .font(.system(size: size * 0.056, weight: .bold, design: .rounded))
            }
            .opacity(0.72)
        }
        .foregroundColor(.white)
        .shadow(color: Color(hex: 0x001420).opacity(0.95), radius: max(3, size * 0.02), y: 1)
        .scaleEffect(scale)
        .allowsHitTesting(false)
    }
}

/// 呼吸界面的步骤条：吸气 / 屏息 / 呼气 / 停顿（有氧与休息为 鼻吸 / 口呼）
struct BreathStepsView: View {
    let steps: [String]
    let active: Int
    let tone: BreathTone
    var height: CGFloat = 26
    var fontSize: CGFloat = 11

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                Text(s)
                    .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                    .tracking(0.2)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .background(
                        RoundedRectangle(cornerRadius: height * 0.42, style: .continuous)
                            .fill(i == active ? tone.main.opacity(0.30) : Color.white.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: height * 0.42, style: .continuous)
                            .stroke(i == active ? tone.main.opacity(0.42) : Color.white.opacity(0.06), lineWidth: 0.8)
                    )
                    .foregroundColor(i == active ? Color(hex: 0xF4E9E6) : .xdSub)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: active)
    }
}

/// 吸气震动开关（iOS 风格小开关）：放在呼吸提示下方；只控制吸气瞬间的手表震动，不改节拍。
struct HapticToggleView: View {
    let on: Bool
    let tone: BreathTone
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: "applewatch")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(on ? tone.hi : .xdSub)
                Text("吸气震动")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundColor(on ? Color(hex: 0xE7DEE6) : .xdSub)
                Spacer(minLength: 6)
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(on
                              ? AnyShapeStyle(LinearGradient(colors: [tone.hi, tone.main], startPoint: .topLeading, endPoint: .bottomTrailing))
                              : AnyShapeStyle(Color.white.opacity(0.10)))
                        .overlay(Capsule(style: .continuous)
                            .stroke(on ? tone.hi.opacity(0.55) : Color.white.opacity(0.16), lineWidth: 1))
                        .frame(width: 46, height: 27)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 21, height: 21)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                        .offset(x: on ? 22 : 3, y: 0)
                }
                .animation(.easeInOut(duration: 0.22), value: on)
                Text(on ? "开" : "关")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundColor(on ? .white : .xdSub)
                    .frame(minWidth: 16)
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressablePlainStyle())
        .accessibilityLabel("吸气时手表震动开关")
        .accessibilityValue(on ? "开" : "关")
    }
}
