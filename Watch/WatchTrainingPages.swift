import SwiftUI

/// 呼吸页配色：与手表新主题统一，仅使用 WatchTheme token
enum WatchBreathTone {
    static func of(_ kind: BreathPhase.Kind) -> BreathTone {
        switch kind {
        case .inhale:
            return BreathTone(main: WatchTheme.neon,
                              hi: WatchTheme.neonHi,
                              deep: WatchTheme.neonDeep,
                              glow: WatchTheme.neon.opacity(0.36),
                              soft: WatchTheme.neon.opacity(0.14))
        case .hold:
            return BreathTone(main: WatchTheme.neon.opacity(0.92),
                              hi: WatchTheme.neonHi,
                              deep: WatchTheme.neonDeep.opacity(0.9),
                              glow: WatchTheme.neon.opacity(0.30),
                              soft: WatchTheme.neonHi.opacity(0.15))
        case .exhale:
            return BreathTone(main: WatchTheme.yellow,
                              hi: WatchTheme.neonHi,
                              deep: WatchTheme.yellowDeep,
                              glow: WatchTheme.yellow.opacity(0.32),
                              soft: WatchTheme.yellow.opacity(0.13))
        case .pause:
            return BreathTone(main: WatchTheme.neon.opacity(0.62),
                              hi: WatchTheme.neonHi.opacity(0.78),
                              deep: WatchTheme.neonDeep.opacity(0.8),
                              glow: WatchTheme.neon.opacity(0.22),
                              soft: WatchTheme.neon.opacity(0.10))
        }
    }
}

// MARK: - 训练详情页：动作要点 + 心率 + 组数 + 重量 ±2.5/5kg + 次数 + 加组 / 下一动作

struct WatchDetailPage: View {
    @EnvironmentObject private var data: DataStore
    @EnvironmentObject private var health: HealthKitManager
    @AppStorage("watch.currentExerciseID") private var pickedID = ""

    @State private var reps = 10
    @State private var weight: Double = 20
    /// 重量每次加减单位：2.5 kg（小哑铃）或 5 kg（大哑铃）
    @State private var weightStep: Double = 2.5
    @State private var praise: LiftPraise?
    @State private var praiseWork: DispatchWorkItem?
    @State private var showLock = false
    @State private var showBreath = false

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
                        weightCard
                        repsCard
                        actionRow
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .overlay(alignment: .top) {
                if let praise {
                    PraiseBanner(praise: praise, compact: true)
                        .padding(.horizontal, 6)
                        .padding(.top, 2)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .zIndex(3)
                }
            }
        }
        .onAppear { prepareDefaults() }
        .onChange(of: exercise.id) { _, _ in prepareDefaults() }
        .onChange(of: data.active?.exerciseID) { _, _ in prepareDefaults() }
        .fullScreenCover(isPresented: $showBreath) {
            WatchBreathSessionView(mode: breathMode)
        }
        .trialLockAlert($showLock, detail: WatchLock.detail)
    }

    private var breathMode: BreathMode {
        if isCardioActive || exercise.category == "有氧" { return .cardio }
        return .strength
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
        .foregroundColor(WatchTheme.yellow)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(WatchTheme.yellow.opacity(0.12)))
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Text(exercise.name)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                Spacer(minLength: 2)
                hrPill
            }
            HStack(spacing: 5) {
                Text(exercise.group)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(.black)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(WatchTheme.neon))
                Text(exercise.equipment)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(WatchTheme.sub)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if active?.isPaused == true {
                    Text("已暂停")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(WatchTheme.neon)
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
    }

    private var cueCard: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(exercise.cueList.prefix(2).enumerated()), id: \.offset) { _, c in
                HStack(alignment: .top, spacing: 5) {
                    Circle()
                        .fill(WatchTheme.neon)
                        .frame(width: 3.5, height: 3.5)
                        .padding(.top, 4)
                    Text(c)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.84))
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
                    .foregroundColor(WatchTheme.yellow)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .watchGlassCard(radius: 16)
    }

    private var weightCard: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                stepButton("minus", label: "重量减 \(Formatters.weight(weightStep)) 公斤") { stepWeight(-weightStep) }
                VStack(spacing: 0) {
                    Text("\(Formatters.weight(weight)) kg")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("重量")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundColor(WatchTheme.sub)
                }
                .frame(maxWidth: .infinity)
                stepButton("plus", label: "重量加 \(Formatters.weight(weightStep)) 公斤") { stepWeight(weightStep) }
            }

            HStack(spacing: 6) {
                ForEach([2.5, 5.0], id: \.self) { step in
                    let on = weightStep == step
                    Button {
                        weightStep = step
                        Haptics.tap()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "dumbbell.fill")
                                .font(.system(size: step == 2.5 ? 10 : 14, weight: .bold))
                            Text(step == 2.5 ? "小哑铃 ±2.5" : "大哑铃 ±5")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .foregroundColor(on ? .black : .white.opacity(0.82))
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(on ? WatchTheme.neon : Color.white.opacity(0.07))
                        )
                        .frame(height: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressablePlainStyle())
                    .accessibilityLabel(step == 2.5 ? "小哑铃：每次加减 2.5 公斤" : "大哑铃：每次加减 5 公斤")
                }
            }
        }
        .padding(10)
        .watchGlassCard(radius: 16)
    }

    private var repsCard: some View {
        HStack(spacing: 6) {
            stepButton("minus", label: "次数减一") {
                reps = max(1, reps - 1)
                Haptics.tap()
            }
            VStack(spacing: 0) {
                Text("\(reps)")
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                Text("次数")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundColor(WatchTheme.sub)
            }
            .frame(maxWidth: .infinity)
            stepButton("plus", label: "次数加一") {
                reps = min(50, reps + 1)
                Haptics.tap()
            }
        }
        .padding(10)
        .watchGlassCard(radius: 16)
    }

    private var actionRow: some View {
        VStack(spacing: 6) {
            Button {
                if locked { showLock = true; return }
                addSet()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: locked ? "lock.fill" : "plus.circle.fill")
                    Text("+1 组")
                }
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
            }
            .buttonStyle(WatchPrimaryButtonStyle())
            .trialLockDimmed(locked)
            .accessibilityLabel(locked ? "记录一组，试用已结束，解锁后继续训练" : "记录一组")

            HStack(spacing: 6) {
                Button {
                    if locked { showLock = true; return }
                    showBreath = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "wind")
                        Text("呼吸")
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                }
                .buttonStyle(WatchSecondaryButtonStyle())
                .trialLockDimmed(locked)
                .accessibilityLabel(locked ? "呼吸引导，试用已结束，解锁后继续训练" : "呼吸引导")

                if let next = WatchWorkout.nextExercise(data: data, after: exercise) {
                    Button {
                        if locked { showLock = true; return }
                        startNext(next)
                    } label: {
                        HStack(spacing: 3) {
                            Text("下一动作")
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                    }
                    .buttonStyle(WatchSecondaryButtonStyle())
                    .trialLockDimmed(locked)
                    .accessibilityLabel(locked ? "开始下一个动作，试用已结束，解锁后继续训练" : "开始下一个动作：\(next.name)")
                }
            }
        }
    }

    private var cardioCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let a = data.active
            let secs = a.map { Int($0.activeSeconds(at: ctx.date)) } ?? 0
            VStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: WatchWorkout.cardioIcon(a?.cardioKind ?? "跑步"))
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(WatchTheme.neon)
                    Text("\(a?.cardioKind ?? "有氧")训练")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer(minLength: 0)
                    if a?.isPaused == true {
                        Text("已暂停")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(WatchTheme.neon)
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
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))
    }

    private func stepButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.08)))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressablePlainStyle())
        .accessibilityLabel(label)
    }

    // MARK: - 逻辑

    private func prepareDefaults() {
        let d = WatchWorkout.defaultSet(data: data, exercise: exercise)
        weight = d.weight
        reps = d.reps
    }

    private func addSet() {
        guard !locked else { showLock = true; return }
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

    private func startNext(_ next: Exercise) {
        guard !locked else { showLock = true; return }
        if data.active?.isPaused == true { data.resumeSession() }
        data.startStrength(exerciseID: next.id)
        pickedID = next.id
        Haptics.tap()
        prepareDefaults()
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
                .foregroundColor(hapticOn ? WatchTheme.neon.opacity(0.92) : WatchTheme.sub)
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
