import SwiftUI
import Combine

/// 有氧进行中全屏页：点「跑步 / 爬坡走 / 单车 / 划船机」后立即进入。
/// 实时显示计时、估算距离/热量、心率；计时每 5 秒同步到手表数据页。
struct CardioSessionView: View {
    let kind: String

    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    @Environment(\.dismiss) private var dismiss
    @State private var showTrialLock = false
    @State private var showPaywall = false

    private var locked: Bool { !data.hasFullAccess }

    /// 每 5 秒把实时估算写回 active，手表端训练数据页可同步看到
    private let liveTimer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    private var isPaused: Bool { data.active?.isPaused == true }

    private var accent: Color {
        switch kind {
        case "跑步": return .xdRed
        case "爬坡走": return .xdAmber
        case "单车": return .xdBlue
        case "划船机": return .xdBlueDeep
        default: return .xdRed
        }
    }

    private var icon: String {
        switch kind {
        case "跑步": return "figure.run"
        case "爬坡走": return "figure.hiking"
        case "单车": return "figure.outdoor.cycle"
        case "划船机": return "figure.rower"
        default: return "figure.mixed.cardio"
        }
    }

    var body: some View {
        ZStack {
            XDTheme.background.ignoresSafeArea()

            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let elapsed = data.active?.activeSeconds(at: ctx.date) ?? 0
                let metrics = CardioEstimator.metrics(kind: kind, seconds: elapsed, weightKG: data.profile.weight)

                VStack(spacing: 0) {
                    header

                    ScrollView {
                        VStack(spacing: 22) {
                            if locked {
                                TrialLockNotice(compact: true)
                            }
                            // 运动类型
                            VStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(accent.opacity(0.16))
                                        .frame(width: 92, height: 92)
                                    Circle()
                                        .stroke(accent.opacity(0.45), lineWidth: 1.5)
                                        .frame(width: 92, height: 92)
                                    Image(systemName: icon)
                                        .font(.system(size: 38, weight: .bold))
                                        .foregroundColor(accent)
                                }
                                Text(kind)
                                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                                    .foregroundColor(.xdText)
                                HStack(spacing: 6) {
                                    Circle().fill(isPaused ? Color.xdAmber : Color.green).frame(width: 7, height: 7)
                                    Text(isPaused ? "已暂停 · 点右上角继续" : "有氧进行中 · 实时记录")
                                        .font(.caption.weight(.bold))
                                        .foregroundColor(isPaused ? .xdAmber : .xdSub)
                                }
                            }
                            .padding(.top, 10)

                            // 大计时
                            Text(Formatters.mmss(Int(elapsed)))
                                .font(.system(size: 68, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(.xdText)
                                .contentTransition(.numericText(countsDown: false))
                                .animation(.linear(duration: 0.2), value: Int(elapsed))

                            // 三项实时数据
                            HStack(spacing: 10) {
                                metricCard(title: "距离", value: String(format: "%.2f", metrics.distanceKM), unit: "km", color: accent, icon: "location.fill")
                                metricCard(title: "消耗", value: "\(Int(metrics.kcal.rounded()))", unit: "kcal", color: .xdAmber, icon: "flame.fill")
                                metricCard(title: "心率", value: health.heartRate > 0 ? "\(health.heartRate)" : "--", unit: "bpm", color: .xdRed, icon: "heart.fill")
                            }

                            Text("保持呼吸节奏，训练数据会实时同步到 Apple Watch")
                                .font(.caption)
                                .foregroundColor(.xdSub)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 12)

                            VStack(spacing: 10) {
                                Button {
                                    finish()
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: locked ? "lock.fill" : "checkmark.circle.fill")
                                        Text("结束并记录").font(.headline)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(JellyButtonStyle(tint: locked ? .xdCard2 : .xdRed))
                                .trialLockDimmed(locked)

                                Button {
                                    Haptics.tap()
                                    dismiss()
                                } label: {
                                    Text("收起 · 继续计时")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                            }
                            .padding(.top, 4)
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                    }
                }
            }
        }
        .onAppear { syncLive() }
        .onReceive(liveTimer) { _ in syncLive() }
        .interactiveDismissDisabled(true)
        .heartRateAlert()
        .trialLockAlert($showTrialLock) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showPaywall = true }
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                Haptics.tap()
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.xdText)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel("收起有氧页面")

            Text("有氧进行中")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(.xdText)
            Spacer()
            // 暂停 / 继续：与手表端同步
            Button {
                guard data.hasFullAccess else { showTrialLock = true; return }
                data.togglePause()
                Haptics.tap()
            } label: {
                Image(systemName: isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(isPaused ? .xdAccent : .xdText)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(isPaused ? Color.xdAccent.opacity(0.24) : Color.white.opacity(0.08)))
                    .overlay(Circle().stroke(isPaused ? Color.xdAccent.opacity(0.65) : Color.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel(isPaused ? "继续训练" : "暂停训练")
            Text(kind)
                .font(.caption.weight(.heavy))
                .foregroundColor(accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(accent.opacity(0.16)))
                .overlay(Capsule().stroke(accent.opacity(0.35), lineWidth: 1))
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private func metricCard(title: String, value: String, unit: String, color: Color, icon: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(color)
            Text(value)
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.xdText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("\(title) · \(unit)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.xdSub)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.xdCard))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(color.opacity(0.22), lineWidth: 1))
    }

    private func syncLive() {
        guard data.hasFullAccess else { return }
        guard let a = data.active, a.mode == "cardio", !a.isPaused else { return }
        let elapsed = a.activeSeconds()
        let m = CardioEstimator.metrics(kind: kind, seconds: elapsed, weightKG: data.profile.weight)
        data.updateCardio(distanceKM: m.distanceKM, kcal: m.kcal, avgHR: health.heartRate)
    }

    private func finish() {
        guard data.hasFullAccess else { showTrialLock = true; return }
        guard let a = data.active, a.mode == "cardio" else { dismiss(); return }
        let elapsed = a.activeSeconds()
        let m = CardioEstimator.metrics(kind: kind, seconds: elapsed, weightKG: data.profile.weight)
        data.updateCardio(distanceKM: m.distanceKM, kcal: m.kcal, avgHR: health.heartRate)
        if let latest = data.active { health.saveWorkout(session: latest) }
        _ = data.finishCardio()
        Haptics.success()
        dismiss()
    }
}
