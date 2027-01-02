import SwiftUI
import UIKit

/// 动作详情页：动作要点 + 呼吸引导（本页直接全屏弹出）
/// 每组次数 / 重量可直接点数字输入；底部固定操作栏显示「本次已完成 X 组」，加组即时反馈，点「完成」记录并返回健身记录主页。
struct TrainDetailView: View {
    /// 当前展示 / 训练的动作（点「开始下一个动作」后切换，不自动开始）
    @State private var current: Exercise

    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    @Environment(\.dismiss) private var dismiss

    @State private var reps = 10
    @State private var weight: Double = 20
    @State private var repsText = "10"
    @State private var weightText = "20"
    @State private var showBreath = false
    @State private var breathMode: BreathMode = .strength
    @State private var showPaywall = false
    @State private var showTrialLock = false
    /// 加组时让计数弹一下，给出明确视觉反馈
    @State private var bump = false
    /// 重量每次加减：2.5 kg（小哑铃）/ 5 kg（大哑铃）
    @State private var weightStep: Double = 2.5
    @State private var praise: LiftPraise?
    @State private var praiseWork: DispatchWorkItem?
    /// 共享元素展开时由 TrainingView 传入：收起面板（原地反向收缩回列表项）
    var onClose: (() -> Void)? = nil

    init(exercise: Exercise, onClose: (() -> Void)? = nil) {
        _current = State(initialValue: exercise)
        self.onClose = onClose
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }

    private enum Field: Hashable { case reps, weight }
    @FocusState private var focused: Field?

    private var cues: [String] { current.cueList }

    /// 当前进行中的力量训练（有氧进行中不算）
    private var activeStrength: ActiveSession? {
        data.active?.mode == "strength" ? data.active : nil
    }

    /// 本次训练是否正在练当前动作
    private var isTrainingThis: Bool { activeStrength?.exerciseID == current.id }

    /// 试用到期且未解锁：只读模式
    private var locked: Bool { !data.hasFullAccess }

    /// 正在练的另一个动作名（用于提示「正在训练：xxx」）
    private var otherExerciseName: String? {
        guard let a = activeStrength, a.exerciseID != current.id else { return nil }
        return a.exerciseID.flatMap { ExerciseLibrary.byID($0)?.name } ?? "其他动作"
    }

    /// 本次训练（当前进行中的力量训练）已完成的总组数
    private var totalSets: Int { activeStrength?.setsDone ?? 0 }

    /// 本动作在本次训练中最近记录的一组
    private var lastSetForExercise: WorkoutSet? {
        guard let a = data.active, a.mode == "strength" else { return nil }
        return data.sets.last { $0.exerciseID == current.id && $0.date >= a.startedAt.addingTimeInterval(-1) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        mannequinCard
                        breathButton
                        if locked {
                            TrialLockNotice()
                        } else {
                            numberEditor
                        }
                        infoRow
                        Color.clear.frame(height: 4)
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    bottomBar
                }
                .sheet(isPresented: $showPaywall) { PaywallView() }
            }
            .overlay(alignment: .top) {
                if let praise {
                    PraiseBanner(praise: praise)
                        .padding(.horizontal, 14)
                        .padding(.top, 6)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .zIndex(3)
                }
            }
            .navigationTitle(current.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: close) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.xdText)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                    }
                    .buttonStyle(PressablePlainStyle())
                    .accessibilityLabel("返回")
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button {
                        commitInput()
                        focused = nil
                    } label: {
                        Label("收起键盘", systemImage: "keyboard.chevron.compact.down")
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(.xdRed)
                }
            }
            .fullScreenCover(isPresented: $showBreath) {
                BreathSheetView(mode: breathMode)
                    // 呼吸页：往下拖 = 退出
                    .swipeDownToDismiss()
            }
        }
        .onAppear {
            // 只带入上次的重量/次数；点进动作不会自动开始锻炼，需要点品牌红「开始锻炼」
            prepareDefaults()
        }
        .onChange(of: focused) { old, new in
            if old == .reps, new != .reps { commitReps() }
            if old == .weight, new != .weight { commitWeight() }
        }
        .heartRateAlert()
        .trialLockAlert($showTrialLock) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showPaywall = true }
        }
    }

    // MARK: - 实时 3D 动作演示主卡（单画布 + 三角度切换 + 播放/调速/拖进度，离线内嵌）

    private var mannequinCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "figure.strengthtraining.traditional")
                Text("动作演示")
                Text("· \(current.name)")
                    .foregroundColor(.xdSub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
                Text(current.equipment)
                    .font(.caption2)
                    .foregroundColor(.xdAmber)
            }
            .font(.system(.headline, design: .rounded).weight(.heavy))
            .foregroundColor(.xdRedLite)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            MannequinPlayerView(exerciseID: current.id)
                .frame(height: 540)
                .background(Color.xdCard2)
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.xdCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.xdRed.opacity(0.20), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - 动作要点卡（替代火柴人）：文字为主体，黑红玻璃质感

    private var cueCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark.seal.fill")
                Text("动作要点")
                Text("· \(current.name)")
                    .foregroundColor(.xdSub)
                Spacer()
                Text(current.equipment)
                    .font(.caption2)
                    .foregroundColor(.xdAmber)
            }
            .font(.system(.headline, design: .rounded).weight(.heavy))
            .foregroundColor(.xdRedLite)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(cues.prefix(4).enumerated()), id: \.offset) { i, c in
                    HStack(alignment: .top, spacing: 8) {
                        Text("0\(i + 1)")
                            .font(.system(.caption2, design: .rounded).weight(.heavy))
                            .foregroundColor(.xdRed)
                            .padding(.top, 1)
                        Text(c)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundColor(.xdText)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [Color.xdRed.opacity(0.14), Color.xdCard],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.xdRed.opacity(0.20), lineWidth: 1)
        )
    }

    // MARK: - 呼吸引导（本页直接弹出，立即出现）

    private var breathButton: some View {
        Button {
            focused = nil
            if data.hasFullAccess {
                breathMode = current.category == "有氧" ? .cardio : .strength
                showBreath = true
            } else {
                showTrialLock = true
            }
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text("呼吸引导").font(.headline)
                    Text(current.breath).font(.caption).foregroundColor(.xdText.opacity(0.8))
                }
                Spacer()
                Image(systemName: data.hasFullAccess ? "wind" : "lock.fill")
            }
            .padding(.horizontal, 16)
        }
        .buttonStyle(JellyButtonStyle(tint: .xdAccentHi))
    }

    // MARK: - 每组次数 / 重量：可直接点数字输入

    private var numberEditor: some View {
        VStack(spacing: 12) {
            numberRow(title: "每组次数",
                      text: $repsText,
                      unit: "次",
                      field: .reps,
                      keyboard: .numberPad,
                      onMinus: { stepReps(-1) },
                      onPlus: { stepReps(1) })

            Divider().background(Color.white.opacity(0.08))

            numberRow(title: "重量",
                      text: $weightText,
                      unit: "kg",
                      field: .weight,
                      keyboard: .decimalPad,
                      onMinus: { stepWeight(-weightStep) },
                      onPlus: { stepWeight(weightStep) })

            weightUnitSelector

            Text("点数字即可直接输入；用两侧 − / + 按所选单位微调")
                .font(.caption2)
                .foregroundColor(.xdSub)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard2))
        .onChange(of: repsText) { _, v in
            if let n = Int(v.trimmingCharacters(in: .whitespaces)), n >= 1, n <= 50 { reps = n }
        }
        .onChange(of: weightText) { _, v in
            let cleaned = v.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
            if let d = Double(cleaned), d >= 0, d <= 300 { weight = d }
        }
    }

    /// 重量加减单位：小哑铃 ±2.5 kg / 大哑铃 ±5 kg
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
                        .frame(height: 44)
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

    private func numberRow(title: String, text: Binding<String>, unit: String,
                           field: Field, keyboard: UIKeyboardType,
                           onMinus: @escaping () -> Void, onPlus: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.xdText)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button(action: onMinus) {
                Image(systemName: "minus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.xdText)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.xdCard))
                    .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 1))
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel("\(title)减一")

            TextField("", text: text)
                .keyboardType(keyboard)
                .multilineTextAlignment(.center)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.xdText)
                .tint(.xdRed)
                .frame(width: 66)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.xdCard))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(focused == field ? Color.xdRed.opacity(0.85) : Color.white.opacity(0.10),
                                lineWidth: focused == field ? 1.6 : 1)
                )
                .focused($focused, equals: field)

            Text(unit)
                .font(.caption.weight(.semibold))
                .foregroundColor(.xdSub)
                .frame(width: 20, alignment: .leading)

            Button(action: onPlus) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.xdText)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.xdCard))
                    .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 1))
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel("\(title)加一")
        }
    }

    // MARK: - 底部固定操作栏：总组数 + 加组 + 完成

    private var bottomBar: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("本次训练已完成")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.xdSub)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(totalSets)")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(bump ? .xdRed : .xdText)
                        .scaleEffect(bump ? 1.22 : 1)
                        .contentTransition(.numericText(value: Double(totalSets)))
                        .animation(.spring(response: 0.28, dampingFraction: 0.55), value: totalSets)
                    Text("组")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.xdSub)
                }

                Spacer(minLength: 8)

                if isTrainingThis, data.active?.isPaused == true {
                    Text("已暂停 · 点 ▶ 继续")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.xdAmber)
                } else if isTrainingThis, let last = lastSetForExercise {
                    Text("本动作：\(last.reps) 次 × \(fmtWeight(last.weight)) kg")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundColor(.xdAmber)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .contentTransition(.numericText(value: Double(last.reps)))
                        .animation(.snappy(duration: 0.25), value: last.reps)
                } else if let other = otherExerciseName {
                    Text("正在训练：\(other)")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.xdAmber)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else {
                    Text("尚未开始")
                        .font(.caption)
                        .foregroundColor(.xdSub)
                }
            }

            if locked {
                // 只读模式：开始与记录按钮置灰，点按提示解锁
                Button {
                    showTrialLock = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                        Text("开始锻炼")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                .trialLockDimmed(true)
                .accessibilityLabel("开始锻炼，试用已结束，解锁后继续训练")

                Text(TrialLock.message)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.xdAmber)
                    .multilineTextAlignment(.center)
            } else if isTrainingThis {
                HStack(spacing: 10) {
                    pauseToggleButton
                    Button {
                        addSet()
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
                        finishWorkout()
                    } label: {
                        Text("完成")
                            .frame(width: 64)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                    .accessibilityLabel("完成训练并返回健身记录")
                }

                if let next = nextExerciseInPlan {
                    Button {
                        startNext()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "forward.end.fill")
                            Text("开始下一个动作 · \(next.name)")
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdBlue))
                    .accessibilityLabel("开始下一个动作：\(next.name)")
                }
            } else {
                Button {
                    startHere()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                        Text(activeStrength == nil ? "开始锻炼" : "开始锻炼 · 切换到此动作")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellyButtonStyle(tint: .xdAccent))
                .accessibilityLabel("开始锻炼")

                Text(activeStrength == nil
                     ? "点「开始锻炼」后可按 +1 组记录；想看今日建议可回首页点红色的开始锻炼"
                     : "开始后会切到本动作，已记录的组数保留")
                    .font(.caption2)
                    .foregroundColor(.xdSub)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(
            Color.xdCard2
                .overlay(alignment: .top) {
                    Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
                }
                .ignoresSafeArea(edges: .bottom)
        )
    }

    /// 训练中暂停 / 继续（与手表端共用同一份暂停状态）
    private var pauseToggleButton: some View {
        let paused = data.active?.isPaused == true
        return Button {
            data.togglePause()
            Haptics.tap()
        } label: {
            Image(systemName: paused ? "play.fill" : "pause.fill")
                .font(.system(size: 14, weight: .heavy))
                .foregroundColor(paused ? .xdAccent : .xdText)
                .frame(width: 40, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(paused ? Color.xdAccent.opacity(0.22) : Color.xdCard)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(paused ? Color.xdAccent.opacity(0.6) : Color.white.opacity(0.10), lineWidth: 1)
                )
        }
        .buttonStyle(PressablePlainStyle())
        .accessibilityLabel(paused ? "继续训练" : "暂停训练")
    }

    /// 带入该动作上次的重量与次数作为默认值
    private func prepareDefaults() {
        guard let last = data.sets.last(where: { $0.exerciseID == current.id }) else { return }
        let r = min(max(last.reps, 1), 50)
        reps = r
        repsText = "\(r)"
        let w = min(max(last.weight, 0), 300)
        weight = w
        weightText = fmtWeight(w)
    }

    private var infoRow: some View {
        HStack {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                Text("实时心率")
                Text(health.heartRate > 0 ? "\(health.heartRate)" : "--")
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(health.heartRate)))
                    .animation(.snappy(duration: 0.25), value: health.heartRate)
            }
            Spacer()
            Label("目标 \(current.target)", systemImage: "target")
        }
        .font(.caption)
        .foregroundColor(.xdSub)
    }

    // MARK: - 开始 / 加组 / 完成

    /// 品牌红「开始锻炼」：明确由用户点按才开始；切换动作时保留本次已做组数
    private func startHere() {
        guard data.hasFullAccess else { showTrialLock = true; return }
        commitInput()
        focused = nil
        if data.active?.isPaused == true { data.resumeSession() }
        data.startStrength(exerciseID: current.id)
        Haptics.success()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) { bump = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            withAnimation(.easeOut(duration: 0.25)) { bump = false }
        }
    }

    private func addSet() {
        guard data.hasFullAccess else { showTrialLock = true; return }
        commitInput()
        focused = nil
        if data.active == nil || data.active?.mode != "strength" {
            data.startStrength(exerciseID: current.id)
        }
        let r = reps
        let w = weight
        if let p = data.addSet(exerciseID: current.id, reps: r, weight: w) {
            showPraise(p)
        }
        Haptics.success()
        // 计数弹一下
        withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) { bump = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            withAnimation(.easeOut(duration: 0.25)) { bump = false }
        }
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

    private func finishWorkout() {
        guard data.hasFullAccess else { showTrialLock = true; return }
        commitInput()
        focused = nil
        if let a = data.active { health.saveWorkout(session: a) }
        data.finishSession()
        Haptics.success()
        close()
    }

    /// 今日计划（我的计划或系统推荐）里的下一个动作
    private var nextExerciseInPlan: Exercise? {
        let ids = data.todayPlan.items.map { $0.exerciseID }
        guard !ids.isEmpty else { return nil }
        if let i = ids.firstIndex(of: current.id) {
            guard i + 1 < ids.count else { return nil }
            return ExerciseLibrary.byID(ids[i + 1])
        }
        return ids.first(where: { $0 != current.id }).flatMap { ExerciseLibrary.byID($0) }
    }

    private func startNext() {
        guard data.hasFullAccess else { showTrialLock = true; return }
        guard let next = nextExerciseInPlan else { return }
        commitInput()
        focused = nil
        if data.active?.isPaused == true { data.resumeSession() }
        data.startStrength(exerciseID: next.id)
        current = next
        prepareDefaults()
        Haptics.tap()
    }

    // MARK: - 输入值提交与微调

    private func commitInput() {
        commitReps()
        commitWeight()
    }

    private func commitReps() {
        let r = min(max(Int(repsText.trimmingCharacters(in: .whitespaces)) ?? reps, 1), 50)
        reps = r
        repsText = "\(r)"
    }

    private func commitWeight() {
        let cleaned = weightText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let w = min(max(Double(cleaned) ?? weight, 0), 300)
        weight = (w * 10).rounded() / 10
        weightText = fmtWeight(weight)
    }

    private func stepReps(_ delta: Int) {
        let base = min(max(Int(repsText.trimmingCharacters(in: .whitespaces)) ?? reps, 1), 50)
        let v = min(max(base + delta, 1), 50)
        reps = v
        repsText = "\(v)"
    }

    private func stepWeight(_ delta: Double) {
        let cleaned = weightText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let base = min(max(Double(cleaned) ?? weight, 0), 300)
        let v = min(max(base + delta, 0), 300)
        weight = (v * 10).rounded() / 10
        weightText = fmtWeight(weight)
    }

    private func fmtWeight(_ v: Double) -> String {
        v == v.rounded() ? String(format: "%.0f", v) : String(format: "%.1f", v)
    }
}
