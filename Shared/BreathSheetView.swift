import SwiftUI

/// 吸 / 屏 / 呼 果冻玻璃呼吸引导。颜色随相位渐变，不是纯色。
struct BreathSheetView: View {
    let mode: BreathMode
    var hapticsEnabled: Bool = false

    @StateObject private var engine = BreathEngine()
    @Environment(\.dismiss) private var dismiss

    private var scale: CGFloat {
        switch engine.current.kind {
        case .inhale: return 0.72 + CGFloat(engine.progress) * 0.48
        case .exhale: return 1.20 - CGFloat(engine.progress) * 0.48
        case .hold: return 1.20
        case .pause: return 0.72
        }
    }

    var body: some View {
        ZStack {
            XDTheme.background.ignoresSafeArea()

            VStack(spacing: 18) {
                Text(mode.rawValue + "呼吸")
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundColor(.xdSub)

                GeometryReader { geo in
                    let base = min(geo.size.width, geo.size.height)
                    ZStack {
                        Circle()
                            .fill(XDTheme.breathGradient(engine.current.kind).opacity(0.18))
                            .frame(width: base * 0.78, height: base * 0.78)
                            .blur(radius: max(8, base * 0.05))
                            .scaleEffect(scale * 1.18)
                            .animation(.easeInOut(duration: 0.2), value: scale)

                        Circle()
                            .fill(XDTheme.breathGradient(engine.current.kind))
                            .frame(width: base * 0.58, height: base * 0.58)
                            .overlay(Circle().stroke(Color.white.opacity(0.28), lineWidth: 1.5))
                            .shadow(color: Color.xdRed.opacity(0.45), radius: max(12, base * 0.08), y: 6)
                            .scaleEffect(scale)
                            .animation(.easeInOut(duration: 0.12), value: scale)

                        VStack(spacing: 4) {
                            Text(engine.phaseLabel)
                                .font(.system(.title, design: .rounded).weight(.bold))
                                .foregroundColor(.xdText)
                            Text(engine.cycleText)
                                .font(.system(.caption2, design: .rounded))
                                .foregroundColor(.xdText.opacity(0.8))
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
                #if os(watchOS)
                .frame(height: 120)
                #else
                .frame(height: 240)
                #endif

                Text(tip)
                    .font(.system(.body, design: .rounded))
                    .foregroundColor(.xdSub)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Button {
                    dismiss()
                } label: {
                    Text("完成")
                }
                .buttonStyle(JellyButtonStyle(tint: .xdRed))
            }
            .padding()
        }
        .onAppear {
            if hapticsEnabled { engine.onInhale = { Haptics.inhale() } }
            engine.start(mode: mode)
        }
        .onDisappear { engine.stop() }
    }

    private var tip: String {
        switch engine.current.kind {
        case .inhale: return "缓慢吸气，感受肋骨向两侧打开"
        case .hold: return "短暂屏息，保持核心稳定"
        case .exhale: return "长长呼气，肩膀放松下沉"
        case .pause: return "自然停顿，准备下一轮"
        }
    }
}
