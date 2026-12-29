import SwiftUI

/// 呼吸页配色：品牌红体系（仅使用 WatchTheme token）
enum WatchBreathTone {
    static func of(_ kind: BreathPhase.Kind) -> BreathTone {
        switch kind {
        case .inhale:
            return BreathTone(main: WatchTheme.accent,
                              hi: WatchTheme.accentHi,
                              deep: WatchTheme.accentDeep,
                              glow: WatchTheme.accent.opacity(0.34),
                              soft: WatchTheme.accent.opacity(0.14))
        case .hold:
            return BreathTone(main: WatchTheme.accent.opacity(0.92),
                              hi: WatchTheme.accentHi,
                              deep: WatchTheme.accentDeep,
                              glow: WatchTheme.accent.opacity(0.30),
                              soft: WatchTheme.accentHi.opacity(0.15))
        case .exhale:
            return BreathTone(main: WatchTheme.yellow,
                              hi: WatchTheme.accentHi,
                              deep: WatchTheme.yellowDeep,
                              glow: WatchTheme.yellow.opacity(0.30),
                              soft: WatchTheme.yellow.opacity(0.12))
        case .pause:
            return BreathTone(main: WatchTheme.accent.opacity(0.62),
                              hi: WatchTheme.accentHi.opacity(0.78),
                              deep: WatchTheme.accentDeep,
                              glow: WatchTheme.accent.opacity(0.20),
                              soft: WatchTheme.accent.opacity(0.10))
        }
    }
}

// MARK: - 第 A 页 · 可调速页（重量 / 次数调节）
// 顶部：— + 重量大数字，右上计时；中部：小哑铃 ±2.5 / 大哑铃 ±5；下面：— 12 次数 +；底部：通栏 +1 组

struct WatchWeightPage: View {
    @EnvironmentObject private var data: DataStore
    @AppStorage("watch.currentExerciseID") private var pickedID = ""

    /// 草稿持久化：左右滑切页时 TabView 会重建本页，@State 会丢，用 AppStorage 保住用户调过的重量与次数
    @AppStorage(WatchSetDraftKey.exerciseID) private var draftExerciseID = ""
    @AppStorage(WatchSetDraftKey.reps) private var reps = 10
    @AppStorage(WatchSetDraftKey.weight) private var weight: Double = 20
    /// 重量每次加减单位：2.5 kg（小哑铃）或 5 kg（大哑铃）
    @AppStorage(WatchSetDraftKey.step) private var weightStep: Double = 2.5
    @State private var praise: LiftPraise?
    @State private var praiseWork: DispatchWorkItem?
    @State private var showLock = false

    private var locked: Bool { !data.hasFullAccess }
    private var exercise: Exercise { WatchWorkout.currentExercise(data: data, pickedID: pickedID) }
    private var active: ActiveSession? { data.active }
    private var isCardioActive: Bool { active?.mode == "cardio" }

    var body: some View {
        ZStack {
            WatchDarkBackground().ignoresSafeArea()

            if isCardioActive {
                cardioNotice
            } else {
                ScrollView {
                    VStack(spacing: 5) {
                        topBlock
                        stepModeRow
                        repsRow
                        addSetButton
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 0)
                    .padding(.bottom, 14)
                }
                .scrollIndicators(.hidden)
            }

            if let praise {
                VStack {
                    PraiseBanner(praise: praise, compact: true)
                        .padding(.horizontal, 6)
                        .padding(.top, 2)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    Spacer()
                }
                .zIndex(3)
            }
        }
        .onAppear { syncDefaultsIfNeeded() }
        .onChange(of: exercise.id) { _, _ in syncDefaultsIfNeeded() }
        .onChange(of: active?.exerciseID) { _, _ in syncDefaultsIfNeeded() }
        .trialLockAlert($showLock, detail: WatchLock.detail)
    }

    // MARK: - 顶部：右上计时 + 重量行（— 20 kg +）

    private var topBlock: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                timerPill
            }
            .frame(height: 14)

            HStack(spacing: 6) {
                roundStepButton("minus",
                                label: "重量减 \(Formatters.weight(weightStep)) 公斤",
                                dimmed: locked) {
                    guardWeightStep(-weightStep)
                }

                VStack(spacing: -3) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(Formatters.weight(weight))
                            .font(.system(size: 27, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.white)
                        Text("kg")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(WatchTheme.sub)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    Text("重量")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundColor(WatchTheme.sub)
                }
                .frame(maxWidth: .infinity)
                .focusable()
                .digitalCrownRotation($weight, from: 0, through: 300, by: weightStep,
                                      sensitivity: .medium, isContinuous: true, isHapticFeedbackEnabled: true)
                .accessibilityLabel("重量 \(Formatters.weight(weight)) 公斤，可旋转表冠调节")

                roundStepButton("plus",
                                label: "重量加 \(Formatters.weight(weightStep)) 公斤",
                                dimmed: locked) {
                    guardWeightStep(weightStep)
                }
            }
            .frame(height: 44)
        }
    }

    private var timerPill: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let secs = data.active.map { Int($0.activeSeconds(at: ctx.date)) } ?? 0
            HStack(spacing: 3) {
                Image(systemName: "timer")
                    .font(.system(size: 8.5, weight: .bold))
                Text(Formatters.mmss(secs))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .foregroundColor(WatchTheme.accent)
        }
    }

    // MARK: - 中部：小哑铃 ±2.5 / 大哑铃 ±5

    private var stepModeRow: some View {
        HStack(spacing: 6) {
            ForEach([2.5, 5.0], id: \.self) { step in
                let on = weightStep == step
                Button {
                    if locked { showLock = true; return }
                    weightStep = step
                    Haptics.tap()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "dumbbell.fill")
                            .font(.system(size: step == 2.5 ? 10 : 14, weight: .bold))
                        Text(step == 2.5 ? "小哑铃 ±2.5" : "大哑铃 ±5")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.68)
                    }
                    .foregroundColor(on ? .white : .white.opacity(0.82))
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(on ? WatchTheme.accent : WatchTheme.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(on ? WatchTheme.accentHi.opacity(0.55) : WatchTheme.hairline, lineWidth: 1)
                    )
                    .frame(height: 42)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressablePlainStyle())
                .trialLockDimmed(locked && !on)
                .accessibilityLabel(step == 2.5 ? "小哑铃：每次加减 2.5 公斤" : "大哑铃：每次加减 5 公斤")
            }
        }
    }

    // MARK: - 次数一栏：—  12 次数  +

    private var repsRow: some View {
        HStack(spacing: 4) {
            roundStepButton("minus", label: "次数减一", dimmed: locked) {
                if locked { showLock = true; return }
                reps = max(1, reps - 1)
                Haptics.tap()
            }

            VStack(spacing: -1) {
                Text("\(reps)")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                Text("次数")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(WatchTheme.sub)
            }
            .frame(maxWidth: .infinity)

            roundStepButton("plus", label: "次数加一", dimmed: locked) {
                if locked { showLock = true; return }
                reps = min(50, reps + 1)
                Haptics.tap()
            }
        }
        .padding(.horizontal, 3)
        .padding(.vertical, 1)
        .watchGlassCard(radius: 16)
    }

    // MARK: - 底部通栏 +1 组

    private var addSetButton: some View {
        Button {
            if locked { showLock = true; return }
            addSet()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: locked ? "lock.fill" : "plus.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                Text("+1 组")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
        }
        .buttonStyle(WatchPrimaryButtonStyle())
        .trialLockDimmed(locked)
        .accessibilityLabel(locked ? "记录一组，试用已结束，解锁后继续训练" : "记录一组")
    }

    private var cardioNotice: some View {
        VStack(spacing: 8) {
            Image(systemName: WatchWorkout.cardioIcon(active?.cardioKind ?? "跑步"))
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(WatchTheme.accent)
            Text("\(active?.cardioKind ?? "有氧")训练中")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("重量与次数记录仅用于力量训练")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(WatchTheme.sub)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 14)
    }

    // MARK: - 组件

    private func roundStepButton(_ icon: String, label: String, dimmed: Bool,
                                 action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(.white)
                .frame(width: 42, height: 42)
                .background(Circle().fill(WatchTheme.cardHi))
                .overlay(Circle().stroke(WatchTheme.hairline, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressablePlainStyle())
        .trialLockDimmed(dimmed)
        .accessibilityLabel(label)
    }

    // MARK: - 逻辑

    /// 仅当动作真的变化时套用该动作默认重量/次数；左右滑切页回来不再重置
    private func syncDefaultsIfNeeded() {
        let id = exercise.id
        guard draftExerciseID != id else { return }
        draftExerciseID = id
        let d = WatchWorkout.defaultSet(data: data, exercise: exercise)
        weight = d.weight
        reps = d.reps
    }

    private func guardWeightStep(_ delta: Double) {
        if locked { showLock = true; return }
        stepWeight(delta)
    }

    private func stepWeight(_ delta: Double) {
        let v = min(max(weight + delta, 0), 300)
        weight = (v * 10).rounded() / 10
        Haptics.tap()
    }

    private func addSet() {
        guard !locked else { showLock = true; return }
        draftExerciseID = exercise.id
        if data.active == nil {
            data.startStrength(exerciseID: exercise.id)
        }
        if data.active?.exerciseID != exercise.id {
            data.startStrength(exerciseID: exercise.id)
        }
        if let p = data.addSet(exerciseID: exercise.id, reps: reps, weight: weight) {
            showPraise(p)
        }
        Haptics.success()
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
}

// MARK: - 第 B 页 · 动作详情页
// 顶部：动作名 + 心率 + 已暂停；标签行 腿 / 自重；要领两条；下方 0 组 + 暂无历史 + 0.0 kcal

struct WatchDetailPage: View {
    @EnvironmentObject private var data: DataStore
    @EnvironmentObject private var health: HealthKitManager
    @AppStorage("watch.currentExerciseID") private var pickedID = ""

    private var locked: Bool { !data.hasFullAccess }
    private var exercise: Exercise { WatchWorkout.currentExercise(data: data, pickedID: pickedID) }
    private var active: ActiveSession? { data.active }
    private var isCardioActive: Bool { active?.mode == "cardio" }

    var body: some View {
        ZStack {
            WatchDarkBackground().ignoresSafeArea()

            ScrollView {
                VStack(spacing: 8) {
                    if locked { lockChip }
                    if isCardioActive {
                        cardioCard
                    } else {
                        headerCard
                        cueCard
                        setCard
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 14)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - 卡片

    private var lockChip: some View {
        HStack(spacing: 4) {
            Image(systemName: "lock.fill")
                .font(.system(size: 9, weight: .bold))
            Text(TrialLock.message)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .foregroundColor(WatchTheme.accentHi)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(WatchTheme.accent.opacity(0.14)))
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text(exercise.name)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Spacer(minLength: 2)
                hrPill
            }
            HStack(spacing: 5) {
                Text(exercise.group)
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(WatchTheme.accent))
                Text(exercise.equipment)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(WatchTheme.sub)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if active?.isPaused == true {
                    Text("已暂停")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(WatchTheme.accentHi)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(WatchTheme.accent.opacity(0.16)))
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .watchGlassCard(radius: 16)
    }

    private var hrPill: some View {
        HStack(spacing: 2) {
            Image(systemName: "heart.fill")
                .font(.system(size: 8))
                .foregroundColor(WatchTheme.red)
            Text(health.heartRate > 0 ? "\(health.heartRate)" : "--")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
            Text("bpm")
                .font(.system(size: 7, weight: .bold))
                .foregroundColor(WatchTheme.sub)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .background(Capsule().fill(WatchTheme.cardHi.opacity(0.65)))
    }

    private var cueCard: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(exercise.cueList.prefix(2).enumerated()), id: \.offset) { _, c in
                HStack(alignment: .top, spacing: 5) {
                    Circle()
                        .fill(WatchTheme.accent)
                        .frame(width: 3.5, height: 3.5)
                        .padding(.top, 4)
                    Text(c)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.86))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .watchGlassCard(radius: 16)
    }

    private var setCard: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text("\(active?.setsDone ?? 0)")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
            Text("组")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(WatchTheme.sub)
            Spacer(minLength: 2)
            VStack(alignment: .trailing, spacing: 1) {
                Text(WatchWorkout.lastSetText(data: data, exercise: exercise))
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundColor(WatchTheme.sub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text(String(format: "%.1f kcal", active?.kcal ?? 0))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(WatchTheme.accentHi)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .watchGlassCard(radius: 16)
    }

    private var cardioCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let a = data.active
            let secs = a.map { Int($0.activeSeconds(at: ctx.date)) } ?? 0
            VStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: WatchWorkout.cardioIcon(a?.cardioKind ?? "跑步"))
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(WatchTheme.accentHi)
                    Text("\(a?.cardioKind ?? "有氧")训练")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer(minLength: 0)
                    if a?.isPaused == true {
                        Text("已暂停")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(WatchTheme.accentHi)
                    }
                }
                Text(Formatters.mmss(secs))
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                HStack(spacing: 6) {
                    statCell(String(format: "%.2f", a?.distanceKM ?? 0), "公里")
                    statCell(String(format: "%.0f", a?.kcal ?? 0), "kcal")
                    statCell(health.heartRate > 0 ? "\(health.heartRate)" : "--", "bpm")
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .watchGlassCard(radius: 18)
        }
    }

    private func statCell(_ value: String, _ label: String) -> some View {
        VStack(spacing: 1) {
            Text(value)
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(WatchTheme.sub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(WatchTheme.cardHi.opacity(0.6)))
    }
}

// MARK: - 呼吸页（分页内嵌）：光点 + 阶段 + 吸气震动提示

struct WatchBreathPage: View {
    @ObservedObject var engine: BreathEngine
    let hapticOn: Bool

    var body: some View {
        let tone = WatchBreathTone.of(engine.current.kind)
        GeometryReader { geo in
            let orb = min(geo.size.width * 0.58, max(44, geo.size.height - 76), 122)
            VStack(spacing: 4) {
                BreathOrbView(tone: tone,
                              label: engine.phaseLabel,
                              seconds: engine.remaining,
                              scale: engine.orbScale,
                              size: orb)
                Text(engine.current.hint)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
                BreathStepsView(steps: engine.phaseSteps,
                                active: engine.activeStep,
                                tone: tone,
                                height: 18, fontSize: 8)
                    .padding(.top, 1)
                    .padding(.horizontal, 4)
                HStack(spacing: 3) {
                    Image(systemName: hapticOn ? "applewatch" : "speaker.slash.fill")
                        .font(.system(size: 8, weight: .semibold))
                    Text(hapticOn ? "吸气瞬间 · 手表震动（息屏也震）" : "震动已关闭 · 节拍照常")
                }
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                .foregroundColor(hapticOn ? WatchTheme.accentHi.opacity(0.95) : WatchTheme.sub)
                .opacity(hapticOn ? 1 : 0.62)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 4)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchRadialBackground())
        .animation(.easeInOut(duration: 0.6), value: engine.current.kind)
    }
}
