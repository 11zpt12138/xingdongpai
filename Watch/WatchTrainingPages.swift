import SwiftUI

/// 手表训练中三页：训练 / 呼吸 / 数据（对应原型 watchBody 的 WU.page 三页）
enum WatchPage: String, CaseIterable, Hashable {
    case train = "训练"
    case breath = "呼吸"
    case stats = "数据"
}

/// 底部三页切换胶囊 + 训练暂停 / 继续。
/// 按钮加大到 30pt 以上高度、间距放宽，运动中和湿手也更好点。
struct WatchPagerBar: View {
    @EnvironmentObject var data: DataStore
    @Binding var page: WatchPage

    var body: some View {
        HStack(spacing: 5) {
            if let active = data.active {
                Button {
                    data.togglePause()
                    Haptics.tap()
                } label: {
                    Image(systemName: active.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(active.isPaused ? .xdGreen : .xdText)
                        .frame(width: 38, height: 32)
                        .background(Capsule().fill(active.isPaused ? Color.xdGreen.opacity(0.34) : Color.white.opacity(0.10)))
                        .overlay(Capsule().stroke(active.isPaused ? Color.xdGreen.opacity(0.85) : Color.white.opacity(0.22), lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressablePlainStyle())
                .accessibilityLabel(active.isPaused ? "继续训练" : "暂停训练")
            }
            ForEach(WatchPage.allCases, id: \.self) { p in
                Button {
                    page = p
                } label: {
                    Text(p.rawValue)
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundColor(p == page ? Color(hex: 0xFF9B92) : .xdText.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(Capsule().fill(p == page ? Color.xdRed.opacity(0.26) : Color.white.opacity(0.08)))
                        .overlay(Capsule().stroke(p == page ? Color.xdRed.opacity(0.60) : Color.white.opacity(0.14), lineWidth: 1))
                        .contentShape(Rectangle())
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

// MARK: - 训练页：动作名 + 要点 + 组数 + 重量 2.5/5kg + 心率 + 记录一组 / 下一个动作

struct WatchTrainPage: View {
    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    let exercise: Exercise

    @State private var reps = 10
    @State private var weight: Double = 20
    /// 重量每次加减单位：2.5 kg（小哑铃）或 5 kg（大哑铃）
    @State private var weightStep: Double = 2.5
    @State private var praise: LiftPraise?
    @State private var praiseWork: DispatchWorkItem?

    private var sets: Int { data.active?.setsDone ?? 0 }
    private var kcal: Double { data.active?.kcal ?? 0 }

    private var prevText: String {
        if let last = data.sets.last(where: { $0.exerciseID == exercise.id }) {
            return "上次 \(Formatters.weight(last.weight))kg × \(last.reps)"
        }
        return "暂无历史"
    }

    private var nextExercise: Exercise? {
        let ids = data.todayPlan.items.map { $0.exerciseID }
        guard !ids.isEmpty else { return nil }
        if let i = ids.firstIndex(of: exercise.id) {
            guard i + 1 < ids.count else { return nil }
            return ExerciseLibrary.byID(ids[i + 1])
        }
        return ids.first(where: { $0 != exercise.id }).flatMap { ExerciseLibrary.byID($0) }
    }

    var body: some View {
        VStack(spacing: 4) {
            // 动作名 + 实时心率
            HStack(spacing: 4) {
                Text(exercise.name)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(.xdText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Spacer(minLength: 2)
                HStack(spacing: 2) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 8))
                        .foregroundColor(.xdRed)
                    Text(health.heartRate > 0 ? "\(health.heartRate)" : "--")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.xdText)
                    Text("bpm")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundColor(.xdSub)
                }
            }

            // 要点（一行，完整要点在「数据」页）
            Text(exercise.cueList.first ?? exercise.cue)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundColor(Color(hex: 0xEFEBF8))
                .lineLimit(1)
                .minimumScaleFactor(0.62)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.xdRed.opacity(0.16))
                )

            // 组数 + 上次 / 消耗
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(sets)")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.xdText)
                Text("组")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.xdSub)
                Spacer(minLength: 2)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(prevText)
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.xdSub)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(data.active?.isPaused == true ? "已暂停" : "\(String(format: "%.1f", kcal)) kcal")
                        .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                        .foregroundColor(.xdAmber)
                        .lineLimit(1)
                }
            }

            // 重量加减：按所选单位每次 ±2.5 / ±5 kg
            HStack(spacing: 4) {
                Button {
                    stepWeight(-weightStep)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(.xdText)
                        .frame(width: 44, height: 30)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.09)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressablePlainStyle())
                .accessibilityLabel("重量减 \(weightStep == 2.5 ? "2.5" : "5") 公斤")

                VStack(spacing: 0) {
                    Text("\(fmtWeight(weight)) kg")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.xdText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("重量")
                        .font(.system(size: 7.5, weight: .semibold))
                        .foregroundColor(.xdSub)
                }
                .frame(maxWidth: .infinity)

                Button {
                    stepWeight(weightStep)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(.xdText)
                        .frame(width: 44, height: 30)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.09)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressablePlainStyle())
                .accessibilityLabel("重量加 \(weightStep == 2.5 ? "2.5" : "5") 公斤")
            }

            // 每次加减单位：小哑铃 ±2.5 / 大哑铃 ±5
            HStack(spacing: 4) {
                ForEach([2.5, 5.0], id: \.self) { step in
                    let on = weightStep == step
                    Button {
                        weightStep = step
                        Haptics.tap()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "dumbbell.fill")
                                .font(.system(size: step == 2.5 ? 9 : 13, weight: .heavy))
                            Text(step == 2.5 ? "小哑铃 ±2.5" : "大哑铃 ±5")
                                .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .foregroundColor(on ? .xdText : .xdSub)
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(on ? Color.xdGreen.opacity(0.26) : Color.white.opacity(0.06))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(on ? Color.xdGreen.opacity(0.75) : Color.white.opacity(0.08), lineWidth: on ? 1.2 : 0.8)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressablePlainStyle())
                    .accessibilityLabel(step == 2.5 ? "小哑铃：每次加减 2.5 公斤" : "大哑铃：每次加减 5 公斤")
                }
            }

            // 记录一组 + 开始下一个动作
            HStack(spacing: 5) {
                Button {
                    addSet()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("+1 组")
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 32)
                }
                .buttonStyle(JellyButtonStyle(tint: .xdRed))
                .accessibilityLabel("记录一组")

                if let next = nextExercise {
                    Button {
                        startNext(next)
                    } label: {
                        HStack(spacing: 2) {
                            Text("下一动作")
                                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdBlue))
                    .accessibilityLabel("开始下一个动作：\(next.name)")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            if let praise {
                PraiseBanner(praise: praise, compact: true)
                    .padding(.horizontal, 2)
                    .padding(.top, 2)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(3)
            }
        }
        .onAppear { prepareDefaults() }
    }

    private func prepareDefaults() {
        if let last = data.sets.last(where: { $0.exerciseID == exercise.id }) {
            reps = min(max(last.reps, 1), 50)
            weight = min(max(last.weight, 0), 300)
        } else {
            reps = 10
            weight = 20
        }
    }

    private func addSet() {
        if data.active == nil { data.startStrength(exerciseID: exercise.id) }
        if data.active?.exerciseID != exercise.id {
            data.startStrength(exerciseID: exercise.id)
        }
        if let p = data.addSet(exerciseID: exercise.id, reps: reps, weight: weight) {
            showPraise(p)
        }
        Haptics.success()
    }

    private func startNext(_ next: Exercise) {
        if data.active?.isPaused == true { data.resumeSession() }
        data.startStrength(exerciseID: next.id)
        Haptics.tap()
    }

    private func showPraise(_ p: LiftPraise) {
        praiseWork?.cancel()
        Haptics.praise()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { praise = p }
        let work = DispatchWorkItem {
            withAnimation(.easeOut(duration: 0.22)) { praise = nil }
        }
        praiseWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: work)
    }

    private func stepWeight(_ delta: Double) {
        let v = min(max(weight + delta, 0), 300)
        weight = (v * 10).rounded() / 10
        Haptics.tap()
    }

    private func fmtWeight(_ v: Double) -> String {
        v == v.rounded() ? String(format: "%.0f", v) : String(format: "%.1f", v)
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
                    Text(hapticOn ? "吸气瞬间 · 手表震动（息屏也震）" : "震动已关闭 · 节拍照常")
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
