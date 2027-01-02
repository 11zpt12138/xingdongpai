import SwiftUI
import Combine

/// 首页「开始锻炼」引导：按今日循证建议先热身（计划自带热身步骤），再逐个动作训练并记录组数。
/// 收起页面会保留当前训练，首页可点「继续锻炼」回来。
struct GuidedWorkoutView: View {
    let plan: DailyPlan
    /// 流体胶囊展开时由 TrainingView 传入：收起面板（反向收缩回胶囊）
    var onClose: (() -> Void)? = nil

    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Stage: Equatable {
        case warmup
        case exercise(Int)
    }

    @State private var stage: Stage = .warmup
    @State private var warmupLeft = 0
    @State private var reps = 10
    @State private var repsText = "10"
    @State private var weight: Double = 20
    /// 重量每次加减单位：2.5 kg（小哑铃）或 5 kg（大哑铃）
    @State private var weightStep: Double = 2.5
    @State private var praise: LiftPraise?
    @State private var praiseWork: DispatchWorkItem?
    @State private var showTrialLock = false
    @State private var showPaywall = false

    /// 组间恢复 → 自动加一组
    @StateObject private var recovery = RecoveryAutoSetEngine()
    @State private var resting = false
    @State private var restLeft = 0
    @State private var restTotal = 90
    @State private var autoEvent: AutoSetEvent?
    @State private var restDetent: RestDetent = .medium

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }

    private let warmupTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private let restTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var items: [PlanExerciseDose] { plan.items }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                XDTheme.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    topBar
                    ScrollView {
                        Group {
                            if !data.hasFullAccess {
                                TrialLockNotice(compact: true)
                                    .padding(.bottom, 8)
                            }
                            switch stage {
                            case .warmup:
                                warmupPage
                            case .exercise(let idx):
                                exercisePage(idx)
                            }
                        }
                        .padding()
                    }
                }
                // ⑤ 阻尼弹性抽屉：组间休息面板（可上下拉，按速度吸附三档）
                if resting {
                    RestDrawer(containerHeight: geo.size.height,
                               detent: $restDetent,
                               reduceMotion: reduceMotion,
                               onExpand: { setRestDetent(.medium) },
                               expanded: restExpandedContent,
                               collapsed: restCollapsedContent)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    if let autoEvent {
                        AutoSetBannerView(event: autoEvent,
                                          onUndo: { undoAutoSet() },
                                          onDismiss: { dismissAutoEvent() })
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    if let praise {
                        PraiseBanner(praise: praise)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .zIndex(3)
            }
            .onAppear {
                if warmupLeft == 0 { warmupLeft = plan.warmupSeconds }
            }
            .onReceive(warmupTimer) { _ in
                guard stage == .warmup, warmupLeft > 0 else { return }
                warmupLeft -= 1
            }
            .onReceive(restTimer) { _ in
                guard resting else { return }
                if restLeft > 0 { restLeft -= 1 }
                recovery.tick(bpm: health.heartRate, hrv: health.hrvSDNN)
                if restLeft <= 0 { finishRest(keepEngine: false) }
            }
            .onChange(of: recovery.pending?.id) { _, _ in
                applyAutoSet()
            }
            .heartRateAlert()
            .trialLockAlert($showTrialLock) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showPaywall = true }
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
    }

    private func setRestDetent(_ target: RestDetent) {
        withAnimation(XDMotion.spring(reduceMotion, response: 0.42, damping: 0.84)) {
            restDetent = target
        }
        Haptics.tap()
    }

    /// 抽屉展开态：组间恢复卡片
    private var restExpandedContent: some View {
        RecoveryRestCard(bpm: health.heartRate,
                         maxHR: health.maxHeartRate,
                         restLeft: restLeft,
                         restTotal: restTotal,
                         phase: recovery.phase,
                         hint: recovery.hint,
                         autoAdded: recovery.autoAdded,
                         autoAddOn: data.autoAddOn,
                         onSkip: { finishRest(keepEngine: false) },
                         onToggleAutoAdd: {
                             data.setAutoAdd(!data.autoAddOn)
                             Haptics.tap()
                         })
    }

    /// 抽屉收起态：一行倒计时 + 心率
    private var restCollapsedContent: some View {
        HStack(spacing: 10) {
            Image(systemName: "timer")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.xdAccent)
            Text("休息 \(Formatters.mmss(max(0, restLeft)))")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.xdText)
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.xdRed)
                Text(health.heartRate > 0 ? "\(health.heartRate)" : "—")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.xdText)
                Text("bpm")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(.xdSub)
            }
            Image(systemName: "chevron.up")
                .font(.system(size: 11, weight: .heavy))
                .foregroundColor(.xdSub)
        }
        .padding(.horizontal, 6)
        .frame(height: 44)
    }

    // MARK: - 顶栏

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                Haptics.tap()
                finishRest()
                recovery.endRest()
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundColor(.xdText)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel("收起，保留当前训练")

            VStack(alignment: .leading, spacing: 1) {
                Text(stageTitle)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(.xdText)
                Text("今日计划：\(plan.title) · \(plan.level) · BMI \(plan.bmiValueText)")
                    .font(.caption2).foregroundColor(.xdSub)
            }
            Spacer()
            if isWarmupStage {
                Text("先热身")
                    .font(.caption.weight(.heavy))
                    .foregroundColor(.xdAccent)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(Color.xdAccent.opacity(0.16)))
            } else {
                Text("已练 \(data.active?.setsDone ?? 0) 组")
                    .font(.caption.weight(.heavy))
                    .monospacedDigit()
                    .foregroundColor(.xdAmber)
                    .contentTransition(.numericText(value: Double(data.active?.setsDone ?? 0)))
                    .animation(.snappy(duration: 0.25), value: data.active?.setsDone ?? 0)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(Color.xdAmber.opacity(0.14)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private var isWarmupStage: Bool {
        if case .warmup = stage { return true }
        return false
    }

    private var stageTitle: String {
        switch stage {
        case .warmup: return "热身"
        case .exercise(let idx): return "动作 \(idx + 1) / \(items.count)"
        }
    }

    // MARK: - 热身页

    private var warmupPage: some View {
        let first = items.first.flatMap { ExerciseLibrary.byID($0.exerciseID) }
        return VStack(spacing: 16) {
            VStack(spacing: 8) {
                ZStack {
                    Circle().fill(Color.xdAccent.opacity(0.14)).frame(width: 148, height: 148)
                    Circle().stroke(Color.xdAccent.opacity(0.40), lineWidth: 2).frame(width: 148, height: 148)
                    VStack(spacing: 2) {
                        Image(systemName: "figure.walk")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.xdAccent)
                        Text(Formatters.mmss(warmupLeft))
                            .font(.system(size: 32, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.xdText)
                            .contentTransition(.numericText(value: Double(warmupLeft)))
                            .animation(.snappy(duration: 0.25), value: warmupLeft)
                        Text("计划热身 \(plan.warmupMinuteText)")
                            .font(.caption2).foregroundColor(.xdSub)
                    }
                }
                Text("先热身，再开练")
                    .font(.title2.bold()).foregroundColor(.xdText)
                Text("今日计划为「\(plan.level)阶段 · BMI \(plan.bmiValueText) \(plan.bmiCategory)」安排了 \(plan.warmup.count) 步热身；热身能提高肌肉温度与发力速率，也让第一组动作更稳（Wilson 2025、Neves 2026）。")
                    .font(.caption).foregroundColor(.xdSub)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 4)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(plan.warmup.enumerated()), id: \.offset) { idx, step in
                    warmupRow("\(idx + 1)", step)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))

            Button {
                beginExercises()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                    Text(first.map { "完成热身 · 开始\($0.name)" } ?? "完成热身 · 开始训练")
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellyButtonStyle(tint: .xdAccent))
            .accessibilityLabel("完成热身并开始第一个动作")

            Text(warmupLeft > 0
                 ? "热身倒计时结束前，如已充分活动开，也可以直接点上方按钮开始第一个动作"
                 : "热身完成，点上方按钮开始第一个动作")
                .font(.caption2).foregroundColor(.xdSub)
                .multilineTextAlignment(.center)
        }
    }

    private func warmupRow(_ n: String, _ step: WarmupStep) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(n)
                .font(.caption.weight(.heavy))
                .foregroundColor(.xdAccent)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.xdAccent.opacity(0.16)))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(step.phase)
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundColor(.xdAccent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.xdAccent.opacity(0.16)))
                    Text(step.title)
                        .font(.subheadline.weight(.heavy))
                        .foregroundColor(.xdText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(step.detail)
                    .font(.caption)
                    .foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private func beginExercises() {
        guard data.hasFullAccess else { showTrialLock = true; return }
        guard let first = items.first, let ex = ExerciseLibrary.byID(first.exerciseID) else {
            close()
            return
        }
        if data.active?.isPaused == true { data.resumeSession() }
        data.startStrength(exerciseID: ex.id)
        prepare(for: first, ex: ex)
        startRecoverySession()
        Haptics.success()
        withAnimation(.easeInOut(duration: 0.2)) { stage = .exercise(0) }
    }

    // MARK: - 动作页

    @ViewBuilder
    private func exercisePage(_ idx: Int) -> some View {
        if idx >= 0, idx < items.count, let ex = ExerciseLibrary.byID(items[idx].exerciseID) {
            let dose = items[idx]
            let done = setsDone(for: ex.id)
            VStack(spacing: 14) {
                progressCard(idx)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(ex.name).font(.title2.bold()).foregroundColor(.xdText)
                            Text("目标 \(dose.doseText) · 组间休息 \(dose.rest)")
                                .font(.subheadline.weight(.semibold)).foregroundColor(.xdAmber)
                        }
                        Spacer(minLength: 6)
                        Text("已做 \(done) 组")
                            .font(.caption.weight(.heavy))
                            .monospacedDigit()
                            .foregroundColor(.xdAccent)
                            .contentTransition(.numericText(value: Double(done)))
                            .animation(.snappy(duration: 0.25), value: done)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(Color.xdAccent.opacity(0.16)))
                    }
                    ForEach(Array(ex.cueList.prefix(3).enumerated()), id: \.offset) { i, c in
                        HStack(alignment: .top, spacing: 8) {
                            Text("0\(i + 1)")
                                .font(.caption2.weight(.heavy))
                                .foregroundColor(.xdRed)
                                .padding(.top, 1)
                            Text(c)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.xdText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text(dose.note)
                        .font(.caption).foregroundColor(.xdSub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))

                inputCard(dose)

                heartCurveCard

                HStack(spacing: 10) {
                    Button {
                        addGuidedSet(ex: ex, dose: dose)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                            Text("+1 组")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle())
                    .accessibilityLabel("记录一组")

                    Button {
                        advance(from: idx)
                    } label: {
                        Text(idx >= items.count - 1 ? "完成训练" : "开始下一个动作")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: idx >= items.count - 1 ? .xdAccent : .xdBlue))
                }

                if let next = nextExercise(from: idx) {
                    Text("下一动作：\(next.name)")
                        .font(.caption2).foregroundColor(.xdSub)
                } else {
                    Text("这是今天计划的最后一个动作，练完点「完成训练」")
                        .font(.caption2).foregroundColor(.xdSub)
                }
            }
        } else {
            VStack(spacing: 10) {
                Text("计划里的动作暂时找不到").foregroundColor(.xdSub)
                Button("关闭") { close() }.buttonStyle(JellyButtonStyle())
            }
        }
    }

    /// 训练页心率曲线（最近 3 分钟）：拖动看历史采样点，松手回到实时位置
    private var heartCurveCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.xdAccent)
                Text("训练心率 · 最近 3 分钟")
                    .font(.caption.weight(.heavy))
                    .foregroundColor(.xdText)
                Spacer(minLength: 4)
                Text(health.heartRate > 0 ? "\(health.heartRate) bpm" : "--")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundColor(.xdSub)
                    .contentTransition(.numericText(value: Double(health.heartRate)))
                    .animation(.snappy(duration: 0.25), value: health.heartRate)
            }
            HeartRateCurveView(samples: health.hrTrace, tint: .xdAccent, chartHeight: 72)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.xdCard2))
        // ⑥ 心率超安全上限：缓慢旋转绿描边 + 呼吸光晕（正常态不渲染）
        .auraGlowBorder(isActive: overSafeLimit, cornerRadius: 16)
        .accessibilityIdentifier("guided_hr_curve")
    }

    /// 心率是否超过本次训练的安全上限（仅该状态显示光晕边框）
    private var overSafeLimit: Bool {
        guard health.heartRate > 0 else { return false }
        let mode = data.active?.mode ?? "strength"
        let range = HeartRateSafety(profile: data.profile).range(for: mode, cardioKind: data.active?.cardioKind)
        return health.heartRate > range.warningHigh
    }

    private func progressCard(_ idx: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("今日计划 · \(plan.title) · \(plan.level)阶段")
                    .font(.caption.weight(.heavy)).foregroundColor(.xdText)
                Spacer()
                Text(plan.focus)
                    .font(.caption2).foregroundColor(.xdSub)
                    .lineLimit(1)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(Color.xdAccent.opacity(0.85))
                        .frame(width: max(10, geo.size.width * CGFloat(idx + 1) / CGFloat(max(items.count, 1))))
                }
            }
            .frame(height: 6)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard2))
    }

    private func inputCard(_ dose: PlanExerciseDose) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                stepperBox(title: "重量",
                           value: Formatters.weight(weight),
                           unit: "kg",
                           minus: { stepWeight(-weightStep) },
                           plus: { stepWeight(weightStep) })
                stepperBox(title: "每组次数",
                           value: repsText,
                           unit: dose.unit,
                           minus: { stepReps(-1) },
                           plus: { stepReps(1) })
            }
            weightUnitSelector
            Text("当前重量每次加减 \(weightStep == 2.5 ? "2.5" : "5") kg；默认按建议次数 \(dose.reps) \(dose.unit)，调整后点「+1 组」记录")
                .font(.caption2).foregroundColor(.xdSub)
                .multilineTextAlignment(.center)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.xdCard2))
    }

    /// 重量加减单位选择：小哑铃 = 每次 ±2.5 kg，大哑铃 = 每次 ±5 kg
    private var weightUnitSelector: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("重量每次加减（点小 / 大哑铃切换）")
                .font(.caption2.weight(.semibold)).foregroundColor(.xdSub)
            HStack(spacing: 8) {
                ForEach([2.5, 5.0], id: \.self) { step in
                    let on = weightStep == step
                    Button {
                        weightStep = step
                        Haptics.tap()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "dumbbell.fill")
                                .font(.system(size: step == 2.5 ? 14 : 21, weight: .heavy))
                            VStack(alignment: .leading, spacing: 0) {
                                Text(step == 2.5 ? "小哑铃" : "大哑铃")
                                    .font(.system(size: 10, weight: .heavy))
                                    .opacity(0.8)
                                Text("每次 ±\(step == 2.5 ? "2.5" : "5") kg")
                                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                            }
                        }
                        .foregroundColor(on ? .xdText : .xdSub)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(on ? Color.xdAccent.opacity(0.22) : Color.xdCard))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(on ? Color.xdAccent.opacity(0.68) : Color.white.opacity(0.08), lineWidth: on ? 1.5 : 1))
                    }
                    .buttonStyle(PressablePlainStyle())
                    .accessibilityLabel(step == 2.5 ? "小哑铃：每次加减 2.5 公斤" : "大哑铃：每次加减 5 公斤")
                }
            }
        }
    }

    private func stepperBox(title: String, value: String, unit: String,
                            minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.caption2.weight(.semibold)).foregroundColor(.xdSub)
            HStack(spacing: 6) {
                Button(action: minus) {
                    Image(systemName: "minus")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(.xdText)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.xdCard))
                }
                .buttonStyle(PressablePlainStyle())
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.xdText)
                        .contentTransition(.numericText(value: Double(value) ?? 0))
                        .animation(.snappy(duration: 0.25), value: value)
                    Text(unit)
                        .font(.caption2.weight(.bold)).foregroundColor(.xdSub)
                }
                .frame(minWidth: 58)
                Button(action: plus) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(.xdText)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.xdCard))
                }
                .buttonStyle(PressablePlainStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard))
    }

    // MARK: - 逻辑

    private func prepare(for dose: PlanExerciseDose, ex: Exercise) {
        let last = data.sets.last(where: { $0.exerciseID == ex.id })
        let r = last?.reps ?? dose.reps
        reps = min(max(r, 1), 50)
        repsText = "\(reps)"
        let w = last?.weight ?? 20
        weight = min(max(w, 0), 300)
    }

    private func addGuidedSet(ex: Exercise, dose: PlanExerciseDose) {
        guard data.hasFullAccess else { showTrialLock = true; return }
        if data.active?.mode != "strength" || data.active?.exerciseID != ex.id {
            data.startStrength(exerciseID: ex.id)
        }
        if let p = data.addSet(exerciseID: ex.id, reps: reps, weight: weight) {
            showPraise(p)
        }
        Haptics.success()
        beginRest(ex: ex, dose: dose)
    }

    // MARK: - 组间恢复 → 自动加一组

    /// 一次训练开始：把最大心率与安全上限交给判定引擎
    private func startRecoverySession() {
        let safety = HeartRateSafety(profile: data.profile).range(for: "strength", cardioKind: nil)
        recovery.startSession(maxHR: health.maxHeartRate, warningHigh: safety.warningHigh)
    }

    /// 记录完一组后开始休息窗口；只有本动作做满计划组数才允许自动加组
    private func beginRest(ex: Exercise, dose: PlanExerciseDose) {
        guard data.autoAddOn else {
            resting = false
            recovery.endRest()
            return
        }
        let done = setsDone(for: ex.id)
        restTotal = restSeconds(dose.rest)
        restLeft = restTotal
        restDetent = .medium
        withAnimation(XDMotion.spring(reduceMotion, response: 0.42, damping: 0.86)) {
            resting = true
        }
        // 峰值心率取「刚才 15 秒内最高的一次」，避免刚好采样到回落中的某一拍
        let recent = health.hrTrace
            .filter { $0.date > Date().addingTimeInterval(-15) }
            .map { $0.bpm }
        let peak = max(health.heartRate, recent.max() ?? 0)
        recovery.beginRest(peak: peak,
                           plannedSetsDone: done >= dose.sets,
                           exerciseID: ex.id)
        #if targetEnvironment(simulator)
        health.simulateRestStarted()
        #endif
    }

    /// 结束休息窗口；keepEngine = false 时连判定一起复位
    private func finishRest(keepEngine: Bool = false) {
        withAnimation(XDMotion.spring(reduceMotion, response: 0.34, damping: 0.9)) {
            resting = false
        }
        restLeft = 0
        if !keepEngine { recovery.endRest() }
        #if targetEnvironment(simulator)
        health.simulateRestEnded()
        #endif
    }

    /// 解析「90–120 秒」这类组间休息文案，取上限作为倒计时秒数
    private func restSeconds(_ text: String) -> Int {
        let numbers = text.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard let m = numbers.max() else { return 90 }
        return min(max(m, 30), 300)
    }

    /// 引擎判定恢复良好 → 直接落一组，并弹出可撤销的横幅
    private func applyAutoSet() {
        guard let e = recovery.pending else { return }
        recovery.acknowledge()
        guard let ex = ExerciseLibrary.byID(e.exerciseID) else { return }
        _ = data.addSet(exerciseID: ex.id, reps: reps, weight: weight)
        Haptics.success()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { autoEvent = e }
    }

    private func undoAutoSet() {
        guard let e = autoEvent else { return }
        _ = data.removeLastSet(exerciseID: e.exerciseID)
        recovery.undo()
        Haptics.tap()
        withAnimation(.easeOut(duration: 0.2)) { autoEvent = nil }
    }

    private func dismissAutoEvent() {
        withAnimation(.easeOut(duration: 0.2)) { autoEvent = nil }
    }

    private func showPraise(_ p: LiftPraise) {
        praiseWork?.cancel()
        Haptics.praise()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) { praise = p }
        let work = DispatchWorkItem {
            withAnimation(.easeOut(duration: 0.25)) { praise = nil }
        }
        praiseWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.2, execute: work)
    }

    private func advance(from idx: Int) {
        guard data.hasFullAccess else { showTrialLock = true; return }
        if idx >= items.count - 1 {
            finishRest()
            recovery.endRest()
            if let a = data.active { health.saveWorkout(session: a) }
            data.finishSession()
            Haptics.success()
            close()
            return
        }
        finishRest()
        let nextIdx = idx + 1
        if let nextEx = ExerciseLibrary.byID(items[nextIdx].exerciseID) {
            data.startStrength(exerciseID: nextEx.id)
            prepare(for: items[nextIdx], ex: nextEx)
            recovery.beginExercise()
        }
        Haptics.tap()
        withAnimation(.easeInOut(duration: 0.2)) { stage = .exercise(nextIdx) }
    }

    private func setsDone(for exID: String) -> Int {
        guard let a = data.active, a.mode == "strength" else { return 0 }
        return data.sets.filter { $0.exerciseID == exID && $0.date >= a.startedAt.addingTimeInterval(-1) }.count
    }

    private func nextExercise(from idx: Int) -> Exercise? {
        let next = idx + 1
        guard next < items.count else { return nil }
        return ExerciseLibrary.byID(items[next].exerciseID)
    }

    private func stepReps(_ delta: Int) {
        let v = min(max(reps + delta, 1), 50)
        reps = v
        repsText = "\(v)"
    }

    private func stepWeight(_ delta: Double) {
        let v = min(max(weight + delta, 0), 300)
        weight = (v * 10).rounded() / 10
    }
}

/// 组间休息抽屉三档高度
fileprivate enum RestDetent: CaseIterable {
    case collapsed, medium, large
}

// MARK: - ⑤ 阻尼弹性抽屉（组间休息面板）

/// 可上下拖动的休息抽屉：拖动超过边界时有橡皮筋阻尼，松手按位置与速度（predictedEnd）吸附到
/// 收起 / medium / large 三档；reduce motion 时改为淡入 + 直接吸附。
private struct RestDrawer<Expanded: View, Collapsed: View>: View {
    let containerHeight: CGFloat
    @Binding var detent: RestDetent
    let reduceMotion: Bool
    let onExpand: () -> Void
    let expanded: Expanded
    let collapsed: Collapsed

    @State private var drag: CGFloat = 0

    private var collapsedHeight: CGFloat { 84 }

    private func height(_ d: RestDetent) -> CGFloat {
        switch d {
        case .collapsed: return collapsedHeight
        case .medium: return min(360, max(300, containerHeight * 0.44))
        case .large: return min(640, containerHeight * 0.80)
        }
    }

    private var currentHeight: CGFloat {
        let base = height(detent)
        let raw = base - drag
        let small = height(.collapsed)
        let big = height(.large)
        if raw > big { return big + XDMotion.rubberBand(raw - big, limit: 64) }
        if raw < small { return max(48, small - XDMotion.rubberBand(small - raw, limit: 52)) }
        return raw
    }

    private var isExpanded: Bool {
        !(detent == .collapsed && drag > -24)
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.white.opacity(0.24))
                .frame(width: 38, height: 5)
                .padding(.top, 9)
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity)

            Group {
                if isExpanded {
                    expanded
                        .padding(.horizontal, 2)
                        .padding(.bottom, 10)
                        .transition(.opacity)
                } else {
                    Button(action: onExpand) {
                        collapsed
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressablePlainStyle())
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
                    .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipped()
        }
        .frame(height: max(48, currentHeight))
        .frame(maxWidth: .infinity)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color(hex: 0x121413).opacity(0.72))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .simultaneousGesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .local)
                .onChanged { value in
                    guard !reduceMotion else { return }
                    drag = value.translation.height
                }
                .onEnded { value in
                    guard !reduceMotion else {
                        drag = 0
                        return
                    }
                    let projected = height(detent) - value.predictedEndTranslation.height
                    let target = RestDetent.allCases.min {
                        abs(height($0) - projected) < abs(height($1) - projected)
                    } ?? .medium
                    withAnimation(XDMotion.spring(reduceMotion, response: 0.42, damping: 0.84)) {
                        detent = target
                        drag = 0
                    }
                    Haptics.tap()
                }
        )
        .animation(XDMotion.spring(reduceMotion, response: 0.36, damping: 0.86), value: detent)
    }
}
