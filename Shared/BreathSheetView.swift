import SwiftUI

/// 呼吸引导全屏页（iPhone 与 Watch 共用）：
/// 近黑深蓝底 + 中心亮白光点与散光（无实心球 / 无光圈）+ 步骤条 + 吸气震动开关。
/// 节拍固定：力量 3-1-3-1 / 有氧 2.4-2.4 / 休息 4-4；开关只控制吸气瞬间的手表震动。
struct BreathSheetView: View {
    let mode: BreathMode

    @EnvironmentObject private var data: DataStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var engine = BreathEngine()

    private var tone: BreathTone { BreathTone.of(engine.current.kind) }

    var body: some View {
        ZStack {
            XDTheme.breathBackground.ignoresSafeArea()

            GeometryReader { geo in
                let orbSize = min(geo.size.width * 0.64, geo.size.height * 0.42, 300)
                VStack(spacing: 0) {
                    header
                        .padding(.top, 6)

                    Spacer(minLength: 4)

                    BreathOrbView(tone: tone,
                                  label: engine.phaseLabel,
                                  seconds: engine.remaining,
                                  scale: engine.orbScale,
                                  size: orbSize)
                        .frame(maxWidth: .infinity)

                    Spacer(minLength: 4)

                    Text(engine.current.hint)
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(Color(hex: 0xF4EFEF))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 6)

                    BreathStepsView(steps: engine.phaseSteps,
                                    active: engine.activeStep,
                                    tone: tone,
                                    height: 32, fontSize: 11.5)
                        .padding(.horizontal, 20)
                        .padding(.top, 11)

                    hapticLine
                        .padding(.top, 11)

                    HapticToggleView(on: data.hapticOn, tone: tone) {
                        let next = !data.hapticOn
                        data.setHaptic(next)
                        Haptics.success()
                    }
                    .padding(.horizontal, 34)
                    .padding(.top, 10)

                    Button {
                        dismiss()
                    } label: {
                        Text("完成")
                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdRed))
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: engine.current.kind)
        .onAppear {
            engine.onInhale = {
                // 吸气瞬间：只让 Apple Watch 震动，手机自身不震；手表端直接本地震动。
                if data.hapticOn { WatchSync.shared.pulseInhaleHaptic() }
            }
            engine.start(mode: mode)
        }
        .onDisappear { engine.stop() }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.white.opacity(0.07)))
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel("关闭呼吸引导")

            Text(mode.rawValue + "呼吸")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(.xdText)

            Spacer(minLength: 4)

            Text(mode.chip)
                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                .foregroundColor(tone.hi)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(tone.main.opacity(0.16)))
                .overlay(Capsule().stroke(tone.main.opacity(0.30), lineWidth: 1))
        }
    }

    private var hapticLine: some View {
        HStack(spacing: 5) {
            Image(systemName: "applewatch")
                .font(.system(size: 12, weight: .semibold))
            if data.hapticOn {
                Text("吸气瞬间 · ")
                Text("手表轻震一次").fontWeight(.heavy).foregroundColor(.white)
            } else {
                Text("震动已关闭 · 呼吸照常")
            }
        }
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .foregroundColor(Color(hex: 0xB3ADC8))
        .opacity(data.hapticOn ? 1 : 0.55)
    }
}
