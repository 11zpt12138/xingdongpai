import SwiftUI

struct WatchProfileView: View {
    @EnvironmentObject var data: DataStore
    @State private var showBreath = false

    private var locked: Bool { !data.hasFullAccess }

    var body: some View {
        ZStack {
            WatchDarkBackground().ignoresSafeArea()

            ScrollView {
                VStack(spacing: 8) {
                    statusCard
                    infoCard
                    hapticCard

                    Button {
                        if locked { return }
                        showBreath = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: locked ? "lock.fill" : "wind")
                            Text("呼吸练习")
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                    }
                    .buttonStyle(WatchSecondaryButtonStyle())
                    .trialLockDimmed(locked)
                    .disabled(locked)
                    .accessibilityLabel(locked ? "呼吸练习，试用已结束，解锁后继续训练" : "呼吸练习")

                    Text("详细资料请在 iPhone 上编辑")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(WatchTheme.sub)
                        .multilineTextAlignment(.center)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 14)
            }
        }
        .fullScreenCover(isPresented: $showBreath) {
            WatchBreathSessionView(mode: data.active?.mode == "cardio" ? .cardio : .strength)
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: data.isPro ? "crown.fill" : (data.trialActive ? "clock.fill" : "lock.fill"))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(data.isPro ? WatchTheme.yellow : (data.trialActive ? WatchTheme.accent : WatchTheme.yellow))
                Text(data.isPro ? "专业版" : (data.trialActive ? "专业版试用" : "只读模式"))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer(minLength: 0)
            }
            if data.isPro {
                Text("已永久解锁")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(WatchTheme.sub)
            } else if data.trialActive {
                Text("试用还剩 \(data.trialLeftText)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(WatchTheme.sub)
            } else {
                Text(TrialLock.message)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(WatchTheme.accentHi)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("历史记录与统计仍可查看；请在 iPhone 解锁后继续训练（¥2 买断永久）")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(WatchTheme.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .watchGlassCard(radius: 16)
    }

    private var infoCard: some View {
        VStack(spacing: 0) {
            infoRow("目标", data.profile.goal)
            Divider().overlay(Color.white.opacity(0.08))
            infoRow("体重", String(format: "%.0f kg", data.profile.weight))
            Divider().overlay(Color.white.opacity(0.08))
            infoRow("BMI", String(format: "%.1f", data.profile.bmi))
            Divider().overlay(Color.white.opacity(0.08))
            infoRow("今日热量", Formatters.kcal(Stats.kcalToday(data.sets, data.cardio)))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .watchGlassCard(radius: 16)
    }

    private var hapticCard: some View {
        Button {
            data.setHaptic(!data.hapticOn)
            Haptics.tap()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: data.hapticOn ? "applewatch" : "speaker.slash.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(data.hapticOn ? WatchTheme.accent : WatchTheme.sub)
                VStack(alignment: .leading, spacing: 1) {
                    Text("吸气震动")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(data.hapticOn ? "吸气时手表震动（息屏也震）" : "已静音 · 节拍照常")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(WatchTheme.sub)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                Text(data.hapticOn ? "开" : "关")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(data.hapticOn ? .white : .white.opacity(0.72))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(data.hapticOn ? WatchTheme.accent : Color.white.opacity(0.10)))
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressablePlainStyle())
        .watchGlassCard(radius: 16)
        .accessibilityLabel("吸气震动开关")
    }

    private func infoRow(_ key: String, _ value: String) -> some View {
        HStack {
            Text(key)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(WatchTheme.sub)
            Spacer()
            Text(value)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
        }
        .frame(minHeight: 28)
    }
}
