import SwiftUI

/// 手表训练中三页：训练 / 呼吸 / 数据（对应原型 watchBody 的 WU.page 三页）
enum WatchPage: String, CaseIterable, Hashable {
    case train = "训练"
    case breath = "呼吸"
    case stats = "数据"
}

/// 底部三页切换胶囊 + 训练暂停 / 继续（点按切换；上下滑也能切页）
struct WatchPagerBar: View {
    @EnvironmentObject var data: DataStore
    @Binding var page: WatchPage

    var body: some View {
        HStack(spacing: 4) {
            if let active = data.active {
                Button {
                    data.togglePause()
                    Haptics.tap()
                } label: {
                    Image(systemName: active.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 9, weight: .heavy))
                        .frame(width: 24, height: 20)
                        .background(Capsule().fill(active.isPaused ? Color.xdGreen.opacity(0.32) : Color.white.opacity(0.05)))
                        .overlay(Capsule().stroke(active.isPaused ? Color.xdGreen.opacity(0.75) : Color.white.opacity(0.08), lineWidth: 0.8))
                        .foregroundColor(active.isPaused ? .xdGreen : .xdSub)
                }
                .buttonStyle(PressablePlainStyle())
                .accessibilityLabel(active.isPaused ? "继续训练" : "暂停训练")
            }
            ForEach(WatchPage.allCases, id: \.self) { p in
                Button {
                    page = p
                } label: {
                    Text(p.rawValue)
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 9)
                        .frame(height: 20)
                        .background(Capsule().fill(p == page ? Color.xdRed.opacity(0.20) : Color.white.opacity(0.05)))
                        .overlay(Capsule().stroke(p == page ? Color.xdRed.opacity(0.45) : Color.white.opacity(0.08), lineWidth: 0.8))
                        .foregroundColor(p == page ? Color(hex: 0xFF9B92) : .xdSub)
                }
                .buttonStyle(PressablePlainStyle())
            }
        }
    }
}

/// 实时心率小条：♥ bpm + 心率区间
struct WatchHRStrip: View {
    @EnvironmentObject var health: HealthKitManager

    var body: some View {
        let z = health.hrZone()
        HStack(spacing: 4) {
            Image(systemName: "heart.fill")
                .font(.system(size: 10))
                .foregroundColor(.xdRed)
            Text(health.heartRate > 0 ? "\(health.heartRate)" : "--")
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.xdText)
            Text("bpm")
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.xdSub)
            Spacer(minLength: 2)
            Text(z == 0 ? "等待读数" : XDTheme.zoneName(z))
                .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(XDTheme.zoneColor(z).opacity(0.18)))
                .foregroundColor(XDTheme.zoneColor(z))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 7)
        .frame(height: 26)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.xdCard))
    }
}

// MARK: - 训练页：动作名 + 要点 + 组数 + 心率 + 记录一组

struct WatchTrainPage: View {
    @EnvironmentObject var data: DataStore
    let exercise: Exercise

    @State private var reps = 10
    @State private var weight: Double = 20

    private var sets: Int { data.active?.setsDone ?? 0 }
    private var kcal: Double { data.active?.kcal ?? 0 }

    private var prevText: String {
        if let last = data.sets.last(where: { $0.exerciseID == exercise.id }) {
            return "上一组 \(Formatters.weight(last.weight))kg × \(last.reps)"
        }
        return "暂无历史"
    }

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 4) {
                Text(exercise.name)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(.xdText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 2)
                Text(exercise.category)
                    .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                    .foregroundColor(.xdAmber)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.xdAmber.opacity(0.14)))
            }

            // 要点卡（替代火柴人）
            VStack(alignment: .leading, spacing: 1) {
                Text("要点")
                    .font(.system(size: 8, weight: .heavy, design: .rounded))
                    .tracking(0.6)
                    .foregroundColor(Color(hex: 0xFF8B81))
                Text(exercise.cueList.first ?? exercise.cue)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(hex: 0xEFEBF8))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [Color.xdRed.opacity(0.18), Color.xdRed.opacity(0.04)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.xdRed.opacity(0.26), lineWidth: 0.8)
            )

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(sets)")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.xdText)
                Text("组")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.xdSub)
                Spacer(minLength: 2)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(prevText)
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.xdSub)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(data.active?.isPaused == true ? "已暂停" : "本次已消耗 \(String(format: "%.1f", kcal)) kcal")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundColor(.xdAmber)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }

            WatchHRStrip()

            Button {
                addSet()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus.circle.fill")
                    Text("+1 组")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellyButtonStyle(tint: .xdRed))
        }
        .frame(maxWidth: .infinity)
    }

    private func addSet() {
        if data.active == nil { data.startStrength(exerciseID: exercise.id) }
        data.addSet(exerciseID: exercise.id, reps: reps, weight: weight)
        Haptics.success()
    }
}

// MARK: - 呼吸页：与手机全屏引导同一套光点 / 散光 / 四阶段配色（同一份节拍）

struct WatchBreathPage: View {
    @ObservedObject var engine: BreathEngine
    let hapticOn: Bool

    var body: some View {
        let tone = BreathTone.of(engine.current.kind)
        GeometryReader { geo in
            // 固定区域约 45pt（提示 + 阶段条 + 震动状态 + 间距），剩余高度全部给光点，
            // 再扣除底部三页切换条，确保小尺寸手表也能完整显示。
            let orb = min(geo.size.width * 0.56, max(36, geo.size.height - 56), 116)
            VStack(spacing: 2) {
                BreathOrbView(tone: tone,
                              label: engine.phaseLabel,
                              seconds: engine.remaining,
                              scale: engine.orbScale,
                              size: orb)
                Text(engine.current.hint)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: 0xF4F0F7))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                BreathStepsView(steps: engine.phaseSteps,
                                active: engine.activeStep,
                                tone: tone,
                                height: 16, fontSize: 7.5)
                    .padding(.top, 1)
                HStack(spacing: 3) {
                    Image(systemName: "applewatch").font(.system(size: 8))
                    Text(hapticOn ? "吸气瞬间 · 手表震动" : "震动已关闭 · 节拍照常")
                }
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .foregroundColor(.xdSub)
                .opacity(hapticOn ? 1 : 0.55)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeInOut(duration: 0.6), value: engine.current.kind)
    }
}

// MARK: - 数据页：实时心率 + 动作要点 + 时间记录

struct WatchStatsPage: View {
    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    let exercise: Exercise

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            VStack(spacing: 5) {
                hrCard
                cuesCard
                timeRow(now: ctx.date)
            }
        }
    }

    private var hrCard: some View {
        let z = health.hrZone()
        let pct = health.heartRate > 0 && health.maxHeartRate > 0
            ? Int((Double(health.heartRate) / Double(health.maxHeartRate) * 100).rounded())
            : 0
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 12))
                    .foregroundColor(Color(hex: 0xFF5B47))
                Text(health.heartRate > 0 ? "\(health.heartRate)" : "--")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.xdText)
                Text("bpm")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.xdSub)
                Spacer(minLength: 2)
                Text(pct > 0 ? "\(pct)% 最大" : "--")
                    .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: 0xFFD9D4))
            }
            HStack(spacing: 4) {
                Text(z == 0 ? "等待手表读数" : XDTheme.zoneName(z))
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .foregroundColor(XDTheme.zoneColor(z))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(XDTheme.zoneColor(z).opacity(0.16)))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: [Color.xdRed.opacity(0.16), Color.white.opacity(0.035)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.xdRed.opacity(z == 4 ? 0.46 : 0.26), lineWidth: 1)
        )
    }

    private var cuesCard: some View {
        VStack(alignment: .leading, spacing: 2.5) {
            Text("动作要点 · \(exercise.name)")
                .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                .tracking(0.4)
                .foregroundColor(Color(hex: 0xFF9B92))
                .lineLimit(1)
            ForEach(Array(exercise.cueList.prefix(3).enumerated()), id: \.offset) { _, c in
                HStack(alignment: .top, spacing: 4) {
                    Circle()
                        .fill(Color(hex: 0xFF6E62))
                        .frame(width: 3.5, height: 3.5)
                        .padding(.top, 4)
                    Text(c)
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .foregroundColor(Color(hex: 0xF2EEF9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: [Color.xdRed.opacity(0.10), Color.white.opacity(0.025)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
    }

    private func timeRow(now: Date) -> some View {
        let a = data.active
        let elapsed = a.map { Int($0.activeSeconds(at: now)) } ?? 0
        let paused = a?.isPaused == true
        let isCardio = exercise.category == "有氧"
        return HStack(spacing: 4) {
            timeCell(Formatters.mmss(elapsed), paused ? "已暂停" : "已训练")
            if isCardio {
                timeCell(String(format: "%.2f", a?.distanceKM ?? 0), "公里")
            } else {
                timeCell("\(a?.setsDone ?? 0)", "已记组")
            }
            timeCell(String(format: "%.1f", a?.kcal ?? 0), "kcal")
        }
    }

    private func timeCell(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.xdText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 8, weight: .semibold))
                .foregroundColor(.xdSub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.045)))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 0.8)
        )
    }
}
