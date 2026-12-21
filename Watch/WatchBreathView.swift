import SwiftUI

struct WatchBreathView: View {
    @EnvironmentObject var data: DataStore
    @State private var mode: BreathMode = .strength
    @State private var show = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if data.hasFullAccess {
                    VStack(spacing: 8) {
                        // watchOS 没有 .segmented 样式，用胶囊按钮选模式
                        HStack(spacing: 4) {
                            ForEach(BreathMode.allCases) { m in
                                Button {
                                    mode = m
                                } label: {
                                    Text(m.rawValue)
                                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 26)
                                        .background(Capsule().fill(mode == m ? Color.xdBlue.opacity(0.30) : Color.white.opacity(0.06)))
                                        .overlay(Capsule().stroke(mode == m ? Color.xdBlue.opacity(0.55) : Color.white.opacity(0.08), lineWidth: 0.8))
                                        .foregroundColor(mode == m ? .xdBlueHi : .xdSub)
                                }
                                .buttonStyle(PressablePlainStyle())
                            }
                        }

                        // 吸气震动开关（手表端直接可切换，不必再进呼吸页找）
                        Button {
                            let next = !data.hapticOn
                            data.setHaptic(next)
                            Haptics.tap()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "applewatch")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(data.hapticOn ? .xdBlueHi : .xdSub)
                                Text("吸气震动")
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundColor(data.hapticOn ? .xdText : .xdSub)
                                Spacer(minLength: 2)
                                Text(data.hapticOn ? "开" : "关")
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundColor(data.hapticOn ? .white : .xdSub)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(data.hapticOn ? Color.xdBlue.opacity(0.75) : Color.white.opacity(0.08)))
                            }
                            .padding(.horizontal, 8)
                            .frame(height: 32)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.05)))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(Color.white.opacity(0.08), lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(PressablePlainStyle())
                        .accessibilityLabel("吸气时手表震动开关")

                        Button { show = true } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "wind")
                                Text("开始呼吸")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(JellyButtonStyle(tint: .xdBlue))
                    }
                    .padding(.vertical, 4)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "lock.fill")
                            .font(.title3)
                            .foregroundColor(.xdRedLite)
                        Text(TrialLock.message)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundColor(.xdText)
                            .multilineTextAlignment(.center)
                        Text("请在 iPhone 的「我的」里解锁专业版（¥2 买断永久）")
                            .font(.caption2)
                            .foregroundColor(.xdSub)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.vertical, 10)
                }
            }
            .navigationTitle("呼吸")
            .fullScreenCover(isPresented: $show) {
                WatchBreathSessionView(mode: mode)
            }
        }
    }
}

/// 手表端独立呼吸全屏页：针对小屏重新排版（紧凑顶栏 + 自适应光点 + 提示 + 四阶段条 + 完成按钮），
/// 确保 41mm / 45mm / Ultra 都能完整显示，不被裁切。
struct WatchBreathSessionView: View {
    let mode: BreathMode

    @EnvironmentObject private var data: DataStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var engine = BreathEngine()

    private var tone: BreathTone { BreathTone.of(engine.current.kind) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            // 固定元素（顶栏 24 + 提示 13 + 阶段条 16 + 完成键 30 + 间距/内边距约 19）之后，
            // 剩余高度全部留给光点，保证 41mm / 45mm / Ultra 都能看到底部「完成」按钮。
            let orb = min(w * 0.56, max(40, h - 102), 104)

            ZStack {
                XDTheme.breathBackground.ignoresSafeArea()

                VStack(spacing: 3) {
                    HStack(spacing: 4) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(Color.white.opacity(0.08)))
                        }
                        .buttonStyle(PressablePlainStyle())
                        .accessibilityLabel("关闭呼吸引导")

                        Text(mode.rawValue + "呼吸")
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundColor(.xdText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Spacer(minLength: 1)

                        Text(mode.chip)
                            .font(.system(size: 7.5, weight: .heavy, design: .rounded))
                            .foregroundColor(tone.hi)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(tone.main.opacity(0.16)))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Image(systemName: "applewatch")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(data.hapticOn ? tone.hi : .xdSub)
                            .opacity(data.hapticOn ? 1 : 0.5)
                            .accessibilityLabel(data.hapticOn ? "吸气震动已开启" : "吸气震动已关闭")
                    }
                    .frame(height: 24)

                    BreathOrbView(tone: tone,
                                  label: engine.phaseLabel,
                                  seconds: engine.remaining,
                                  scale: engine.orbScale,
                                  size: orb)
                        .frame(maxWidth: .infinity)

                    Text(engine.current.hint)
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .foregroundColor(Color(hex: 0xF4EFEF))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 2)

                    BreathStepsView(steps: engine.phaseSteps,
                                    active: engine.activeStep,
                                    tone: tone,
                                    height: 16, fontSize: 7.5)
                        .padding(.horizontal, 4)
                        .padding(.top, 1)

                    Button {
                        dismiss()
                    } label: {
                        Text("完成")
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundColor(.xdText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(Color.xdRed.opacity(0.88))
                            )
                    }
                    .buttonStyle(PressablePlainStyle())
                    .padding(.top, 1)
                }
                .padding(.horizontal, 6)
                .padding(.top, 1)
                .padding(.bottom, 3)
                .frame(width: w, height: h)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: engine.current.kind)
        .onAppear {
            // 申请延长运行时：手表息屏后仍继续按呼吸节拍震动（Info.plist: mindfulness）
            WatchRuntimeSession.shared.start()
            engine.onInhale = {
                if data.hapticOn { Haptics.inhale() }
            }
            engine.start(mode: mode)
        }
        .onDisappear {
            engine.stop()
            WatchRuntimeSession.shared.stop()
        }
    }
}
