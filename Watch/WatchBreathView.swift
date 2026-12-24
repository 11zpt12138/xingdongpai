import SwiftUI

/// 独立呼吸入口页（保留原有模式选择与吸气震动开关，配色统一为深酒红）
struct WatchBreathView: View {
    @EnvironmentObject var data: DataStore
    @State private var mode: BreathMode = .strength
    @State private var show = false

    var body: some View {
        NavigationStack {
            ZStack {
                WatchRadialBackground().ignoresSafeArea()
                ScrollView {
                    if data.hasFullAccess {
                        VStack(spacing: 8) {
                            HStack(spacing: 4) {
                                ForEach(BreathMode.allCases) { m in
                                    Button {
                                        mode = m
                                        Haptics.tap()
                                    } label: {
                                        Text(m.rawValue)
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 30)
                                            .background(Capsule().fill(mode == m ? WatchTheme.accent : XDLevel.l2))
                                            .foregroundColor(mode == m ? XDLevel.l4 : WatchTheme.sub)
                                            .frame(height: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(PressablePlainStyle())
                                }
                            }

                            Button {
                                let next = !data.hapticOn
                                data.setHaptic(next)
                                Haptics.tap()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: data.hapticOn ? "applewatch" : "speaker.slash.fill")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(data.hapticOn ? WatchTheme.accentHi : WatchTheme.sub)
                                    Text("吸气震动")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundColor(data.hapticOn ? XDLevel.l4 : WatchTheme.sub)
                                    Spacer(minLength: 2)
                                    Text(data.hapticOn ? "开" : "关")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundColor(data.hapticOn ? XDLevel.l4 : WatchTheme.sub)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(data.hapticOn ? WatchTheme.accent : XDLevel.l2))
                                }
                                .padding(.horizontal, 8)
                                .frame(height: 44)
                                .watchGlassCard(radius: 12)
                            }
                            .buttonStyle(PressablePlainStyle())
                            .accessibilityLabel("吸气时手表震动开关")

                            Button { show = true } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "wind")
                                    Text("开始呼吸")
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                            }
                            .buttonStyle(WatchPrimaryButtonStyle())
                        }
                        .padding(.vertical, 4)
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "lock.fill")
                                .font(.title3)
                                .foregroundColor(WatchTheme.yellow)
                            Text(TrialLock.message)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(XDLevel.l4)
                                .multilineTextAlignment(.center)
                            Text("请在 iPhone 的「我的」里解锁专业版（¥2 买断永久）")
                                .font(.caption2)
                                .foregroundColor(WatchTheme.sub)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 10)
                    }
                }
            }
            .navigationTitle("呼吸")
            .fullScreenCover(isPresented: $show) {
                WatchBreathSessionView(mode: mode)
            }
        }
    }
}

/// 手表端独立呼吸全屏页：自适应光点 + 提示 + 四阶段条 + 完成按钮
struct WatchBreathSessionView: View {
    let mode: BreathMode

    @EnvironmentObject private var data: DataStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var engine = BreathEngine()

    private var tone: BreathTone { WatchBreathTone.of(engine.current.kind) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let orb = min(w * 0.56, max(40, h - 102), 104)

            ZStack {
                WatchRadialBackground().ignoresSafeArea()

                VStack(spacing: 3) {
                    HStack(spacing: 4) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(XDLevel.l4)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(XDLevel.l2))
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressablePlainStyle())
                        .accessibilityLabel("关闭呼吸引导")

                        Text(mode.rawValue + "呼吸")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(XDLevel.l4)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Spacer(minLength: 1)

                        Text(mode.chip)
                            .font(.system(size: 7.5, weight: .bold, design: .rounded))
                            .foregroundColor(tone.hi)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(tone.main.opacity(0.18)))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Image(systemName: data.hapticOn ? "applewatch" : "speaker.slash.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(data.hapticOn ? tone.hi : WatchTheme.sub)
                            .opacity(data.hapticOn ? 1 : 0.5)
                            .accessibilityLabel(data.hapticOn ? "吸气震动已开启" : "吸气震动已关闭")
                    }
                    .frame(height: 28)

                    BreathOrbView(tone: tone,
                                  label: engine.phaseLabel,
                                  seconds: engine.remaining,
                                  scale: engine.orbScale,
                                  size: orb)
                        .frame(maxWidth: .infinity)

                    Text(engine.current.hint)
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundColor(XDLevel.l4)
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
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                    }
                    .buttonStyle(WatchPrimaryButtonStyle())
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
