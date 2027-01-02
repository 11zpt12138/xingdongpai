import SwiftUI

struct TrainingView: View {
    /// 共享元素 / 胶囊形变展开时通知外层隐藏悬浮底栏
    var hideTabBar: Binding<Bool>? = nil

    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    @EnvironmentObject var sync: WatchSync
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 全屏页路由：仅剩有氧进行中（引导训练改为胶囊形变原地展开面板）
    private enum FullRoute: Identifiable {
        case cardio(String)

        var id: String {
            switch self {
            case .cardio(let kind): return "cardio-\(kind)"
            }
        }
    }

    /// 拉伸提醒 / 解锁页共用同一个 sheet（动作详情改为共享元素原地展开）
    private enum SheetRoute: Identifiable {
        case stretch
        case paywall
        var id: String {
            switch self {
            case .stretch: return "stretch"
            case .paywall: return "paywall"
            }
        }
    }

    @State private var query = ""
    @State private var group = "全部"
    @State private var sheetRoute: SheetRoute?
    @State private var fullRoute: FullRoute?
    @State private var cardioKind = "跑步"
    @State private var showTrialLock = false
    /// 列表首次出现才播弹簧交错入场（只播一次，滚动复用不重播）
    @State private var planShown = false
    @State private var libraryShown = false
    /// ③ 共享元素展开：当前展开的动作 + 来源行唯一键（计划行 / 动作库行可能同 id）
    @Namespace private var detailNS
    @State private var expandedExercise: Exercise?
    @State private var detailKey = ""
    /// ② 流体胶囊形变：开始训练胶囊 → 训练面板
    @Namespace private var morphNS
    @State private var morphPlan: DailyPlan?
    @State private var morphExpanded = false

    private func setTabBarHidden(_ hidden: Bool) {
        guard let hideTabBar else { return }
        if hideTabBar.wrappedValue != hidden { hideTabBar.wrappedValue = hidden }
    }

    /// 试用到期且未解锁：只读模式（可看计划与动作库，不能开始训练）
    private var locked: Bool { !data.hasFullAccess }

    /// 今日训练计划：启用了「我的每周计划」且今天有动作时用用户自己的计划；否则按「阶段 × BMI」推荐
    private var plan: DailyPlan {
        data.todayPlan
    }

    /// 我的计划今天为休息日时的说明
    private var myPlanRestNote: String? {
        guard data.myPlan.on, data.myPlan.todayItems().isEmpty else { return nil }
        return "我的每周计划今天为休息日，以下为系统推荐；想休息可只做拉伸或轻松快走。"
    }

    private var filtered: [Exercise] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = ExerciseLibrary.inGroup(group)
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.name.localizedCaseInsensitiveContains(q) ||
            $0.group.localizedCaseInsensitiveContains(q) ||
            $0.target.localizedCaseInsensitiveContains(q) ||
            $0.equipment.localizedCaseInsensitiveContains(q)
        }
    }

    /// 首屏英雄动作：与 03-hero-squat.png / 文案「杠铃深蹲」一致，取自已验收的 684 动作库
    private let heroExerciseID = "barbell-squat"

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()

                GeometryReader { geo in
                    let h = geo.size.height
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 0) {
                            firstScreen(height: h + 140, heroHeight: h * 0.52 + 40)

                            // 下一屏：原先的实时心率 / Zone / 今日计划 / 热身 / 动作清单降级到此处
                            VStack(spacing: 16) {
                                heartStrip
                                if locked { TrialLockNotice() }
                                todayPlanCard

                                if let active = data.active, !locked {
                                    activeCard(active)
                                }

                                librarySection
                                cardioSection
                            }
                            .padding()
                        }
                        .padding(.bottom, 108)
                    }
                }
                .opacity(morphExpanded ? 0 : 1)

                // ③ 共享元素展开：动作列表项原地放大成详情页，返回反向收缩
                if let ex = expandedExercise {
                    TrainDetailView(exercise: ex, onClose: { collapseDetail() })
                        .matchedIf(!reduceMotion, id: "detail-\(detailKey)", in: detailNS, isSource: true)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .transition(.opacity)
                        .ignoresSafeArea()
                        .zIndex(20)
                        // 任意详情页：从上往下拖 = 退出这一页
                        .swipeDownToDismiss(on: { collapseDetail() })
                }

                // ② 流体胶囊形变：开始训练胶囊像水滴延展成训练面板
                if morphExpanded, let plan = morphPlan {
                    GuidedWorkoutView(plan: plan, onClose: { collapseMorph() })
                        .matchedIf(!reduceMotion, id: "startPanel", in: morphNS, isSource: true)
                        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                        .transition(.opacity)
                        .ignoresSafeArea()
                        .zIndex(30)
                        // 训练面板：从上往下拖 = 退出训练面板
                        .swipeDownToDismiss(on: { collapseMorph() })
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .frStartWorkoutRequested)) { _ in
                startTodayWorkout(plan)
            }
            .onAppear {
                // 入场弹簧交错只在「本次启动第一次进首页」播一次：
                // 之后从详情/面板/其它 tab 回到首页一律直接到位，不再重播（否则会像东西弹一下冒出来）
                if XDHomeEntrance.played {
                    withTransaction(.noAnimation) {
                        planShown = true
                        libraryShown = true
                    }
                } else if !libraryShown {
                    XDHomeEntrance.played = true
                    DispatchQueue.main.async {
                        planShown = true
                        libraryShown = true
                    }
                }
                // UI 测试专用：-uitestExercise <id> 启动参数自动打开对应动作详情（不传参时无任何影响）
                let args = ProcessInfo.processInfo.arguments
                if let i = args.firstIndex(of: "-uitestExercise"), i + 1 < args.count,
                   let ex = ExerciseLibrary.byID(args[i + 1]) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        detailKey = "uitest-\(ex.id)"
                        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)) {
                            expandedExercise = ex
                        }
                        setTabBarHidden(true)
                    }
                }
            }
            .fullScreenCover(item: $fullRoute) { route in
                switch route {
                case .cardio(let kind):
                    CardioSessionView(kind: kind)
                        // 有氧进行中：往下拖 = 退出
                        .swipeDownToDismiss()
                }
            }
            .navigationTitle("健身记录")
            .navigationBarHidden(true)
            // 单一 sheet 入口：训练结束后展示拉伸放松提醒 / 解锁购买
            .sheet(item: $sheetRoute) { route in
                switch route {
                case .stretch:
                    StretchReminderView()
                case .paywall:
                    PaywallView()
                }
            }
            .onChange(of: data.stretchPending) { _, pending in
                guard pending else { return }
                // 等训练全屏页 / 详情页收起后再弹拉伸提醒
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    guard data.stretchPending else { return }
                    data.consumeStretchReminder()
                    sheetRoute = .stretch
                }
            }
            .heartRateAlert()
            .trialLockAlert($showTrialLock) {
                // 等弹窗收起后再拉起购买页
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { sheetRoute = .paywall }
            }
        }
    }

    // MARK: - 首屏：3D 动作大图 + 一句大标题 + 唯一品牌红 CTA + 两张玻璃卡

    private var todayDateText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEE"
        return f.string(from: Date())
    }

    private func firstScreen(height: CGFloat, heroHeight: CGFloat) -> some View {
        let heroH = heroHeight
        return VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                // hero 层：环境光由全局 AmbientLightView 提供（避免裁切出硬边），透明底 3D 模型整体上抬
                MannequinPlayerView(exerciseID: heroExerciseID)
                    .frame(height: heroH)
                    .scaleEffect(1.01, anchor: .top)
                    .offset(y: -66)

                VStack(alignment: .leading, spacing: 2) {
                    Text("该练了。")
                        .font(.system(size: 44, weight: .heavy, design: .rounded))
                        .tracking(-1.2)
                        .foregroundColor(.xdText)
                    Text("杠铃深蹲 · 4 组 × 8 · 约 38 分钟")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundColor(.xdSub)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 10)
            }
            .frame(height: heroH)
            .clipped()
            .overlay(alignment: .topLeading) {
                HStack {
                    Text("今天 · 腿")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.xdText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(0.11)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                    Spacer(minLength: 0)
                    Text(todayDateText)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.xdSub)
                }
                .padding(.horizontal, 24)
                .padding(.top, 54)
            }

            // 全屏唯一高饱和强调色元素；② 点击后胶囊原地延展成训练面板
            Button {
                startTodayWorkout(plan)
            } label: {
                Text(locked ? "解锁后开始训练" : (data.active == nil ? "开始训练" : "继续训练"))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    .background(
                        Capsule()
                            .fill(LinearGradient(colors: [Color(hex: 0xFF5F52), Color(hex: 0xE8392F)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .overlay(
                                Capsule()
                                    .stroke(LinearGradient(colors: [Color.white.opacity(0.26), Color.white.opacity(0.04)],
                                                           startPoint: .top, endPoint: .bottom),
                                            lineWidth: 1)
                            )
                    )
                    .shadow(color: Color.xdAccent.opacity(0.32), radius: 17, y: 7)
                    .matchedIf(!reduceMotion, id: "startPanel", in: morphNS, isSource: !morphExpanded)
                    .opacity(morphExpanded ? 0 : 1)
            }
            .buttonStyle(PressablePlainStyle())
            .disabled(morphExpanded)
            .allowsHitTesting(!morphExpanded)
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .accessibilityLabel(locked
                                ? "开始锻炼，试用已结束，解锁后继续训练"
                                : (data.active == nil ? "开始锻炼，先热身再按今日计划训练" : "继续锻炼"))

            VStack(spacing: 14) {
                coachAdviceCard
                summaryNumbersCard
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)

            Spacer(minLength: 0)
        }
        .frame(height: height)
    }

    private var coachAdviceCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("教练建议")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.xdText3)
            Text("今天先降 2.5kg，把底部稳满两秒。")
                .font(.system(size: 15.5, weight: .medium))
                .foregroundColor(.xdText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
        // ① 按压 3D 倾斜 + 镜面高光跟手
        .tilt3DHighlight(cornerRadius: 26)
    }

    private var summaryNumbersCard: some View {
        HStack(spacing: 0) {
            statCell("128", "平均心率")
            divider
            statCell("2.7", "总容量 吨")
            divider
            statCell("4", "连续天数")
        }
        .padding(.vertical, 16)
        .glassCard()
    }

    private func statCell(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.xdText)
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.xdText3)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.09))
            .frame(width: 1, height: 34)
    }

    // MARK: - 首页顶部：今日训练计划（在动作库上方）

    private var todayPlanCard: some View {
        let plan = data.todayPlan
        return VStack(alignment: .leading, spacing: 10) {
            planHeader(plan)
            HStack(spacing: 6) {
                planPill("\(plan.level)阶段", color: .xdAccent)
                planPill("BMI \(plan.bmiValueText) · \(plan.bmiCategory)", color: .xdBlue)
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(plan.title).font(.headline).foregroundColor(.xdText)
                Text("\(plan.focus) · \(plan.subtitle)")
                    .font(.caption).foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = myPlanRestNote {
                    Text(note)
                        .font(.caption2.weight(.semibold)).foregroundColor(.xdAmber)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            planWarmupBox(plan)
            planItemsBox(plan)
            if let cardio = plan.cardio {
                planCardioBox(cardio)
            }
            planStartButton(plan)
            Text("依据：\(plan.evidenceTags)")
                .font(.system(size: 10))
                .foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.xdCard))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.xdAccent.opacity(0.25), lineWidth: 1))
    }

    private func planHeader(_ plan: DailyPlan) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill").foregroundColor(.xdRed)
            Text("今日训练计划")
                .font(.title3.bold()).foregroundColor(.xdText)
            Spacer(minLength: 6)
            Text("\(plan.items.count) 个动作")
                .font(.caption).foregroundColor(.xdAmber)
        }
    }

    /// 第一步：热身（系统计划自带，不热身不进入正式动作）
    private func planWarmupBox(_ plan: DailyPlan) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: "figure.walk").foregroundColor(.xdAccent)
                Text("① 先热身 \(plan.warmupMinuteText)")
                    .font(.subheadline.weight(.heavy)).foregroundColor(.xdAccent)
                Spacer(minLength: 4)
                Text("\(plan.warmup.count) 步")
                    .font(.caption2).foregroundColor(.xdSub)
            }
            Text(plan.warmupSummary)
                .font(.caption).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdAccent.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.xdAccent.opacity(0.28), lineWidth: 1))
    }

    /// 第二步：正式动作（点动作只看详情，不会自动开始）
    private func planItemsBox(_ plan: DailyPlan) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text("② 正式动作")
                    .font(.subheadline.weight(.heavy)).foregroundColor(.xdText)
                Spacer()
                Text("点动作看要点")
                    .font(.caption2).foregroundColor(.xdSub)
            }
            ForEach(Array(plan.items.enumerated()), id: \.offset) { idx, item in
                planItemRow(idx: idx, item: item)
            }
        }
    }

    @ViewBuilder
    private func planItemRow(idx: Int, item: PlanExerciseDose) -> some View {
        if let ex = ExerciseLibrary.byID(item.exerciseID) {
            let rowKey = "plan-\(ex.id)"
            Button {
                openDetail(ex, key: rowKey)
            } label: {
                HStack(spacing: 8) {
                    Text("\(idx + 1)")
                        .font(.caption.weight(.heavy))
                        .foregroundColor(.xdRed)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.xdRed.opacity(0.16)))
                    Text(ex.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.xdText)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(item.doseText)
                        .font(.caption.weight(.heavy))
                        .foregroundColor(.xdAmber)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.xdSub)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 11).fill(Color.xdCard2))
                .contentShape(Rectangle())
                .tilt3DHighlight(cornerRadius: 11)
            }
            .buttonStyle(PressablePlainStyle())
            .matchedIf(!reduceMotion, id: "detail-\(rowKey)", in: detailNS, isSource: detailKey != rowKey)
            .opacity(expandedExercise != nil && detailKey == rowKey ? 0 : 1)
            .opacity(planShown ? 1 : 0)
            .offset(y: planShown ? 0 : 10)
            .animation(.spring(response: 0.45, dampingFraction: 0.8).delay(Double(min(idx, 8)) * 0.04),
                       value: planShown)
        }
    }

    private func planCardioBox(_ cardio: PlanCardioDose) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "figure.run").foregroundColor(.xdBlue).padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text("③ 有氧 · \(cardio.exerciseName) · \(cardio.durationText)")
                    .font(.caption.weight(.heavy)).foregroundColor(.xdBlue)
                Text(cardio.note)
                    .font(.caption2).foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdBlue.opacity(0.10)))
    }

    /// 明显的开始锻炼入口：点击后从热身开始；只读模式下置灰并提示解锁
    private func planStartButton(_ plan: DailyPlan) -> some View {
        let active = data.active
        let isLocked = locked
        return Button {
            if isLocked { showTrialLock = true; return }
            startTodayWorkout(plan)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isLocked
                      ? "lock.fill"
                      : (active == nil
                         ? "play.fill"
                         : (active?.isPaused == true ? "play.circle.fill" : "arrow.up.left.and.arrow.down.right")))
                    .font(.system(size: 18, weight: .heavy))
                VStack(alignment: .leading, spacing: 1) {
                    Text(active == nil || isLocked ? "开始锻炼" : "继续锻炼")
                        .font(.system(size: 19, weight: .heavy, design: .rounded))
                    Text(isLocked
                         ? TrialLock.message
                         : (active == nil
                            ? "先热身 \(plan.warmupMinuteText) → 再开始 \(plan.items.count) 个动作"
                            : (active?.isPaused == true ? "当前训练已暂停，点击继续" : "当前训练进行中，点击继续")))
                        .font(.caption.weight(.semibold))
                        .opacity(0.92)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .opacity(0.9)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(JellyButtonStyle(tint: isLocked ? .xdCard2 : .xdAccent))
        .trialLockDimmed(isLocked)
        .accessibilityLabel(isLocked
                            ? "开始锻炼，试用已结束，解锁后继续训练"
                            : (active == nil ? "开始锻炼，先热身再按今日计划训练" : "继续锻炼"))
    }

    private func planPill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundColor(.xdText)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(color.opacity(0.22)))
            .overlay(Capsule().stroke(color.opacity(0.45), lineWidth: 1))
    }

    // MARK: - 共享元素展开 / 胶囊形变

    /// ③ 原地展开动作详情（不弹 sheet、不 push）
    private func openDetail(_ ex: Exercise, key: String) {
        guard expandedExercise == nil, !morphExpanded else { return }
        Haptics.tap()
        detailKey = key
        setTabBarHidden(true)
        withAnimation(XDMotion.spring(reduceMotion, response: 0.42, damping: 0.86)) {
            expandedExercise = ex
        }
    }

    private func collapseDetail() {
        // 收回时不做弹簧/缩放入场：直接切回首页，避免“退回主界面时整页弹一下”
        Haptics.tap()
        withTransaction(.noAnimation) {
            expandedExercise = nil
            detailKey = ""
            setTabBarHidden(morphExpanded)
        }
    }

    /// ② 胶囊原地延展成训练面板
    private func expandMorph(_ plan: DailyPlan) {
        guard !morphExpanded, expandedExercise == nil else { return }
        morphPlan = plan
        setTabBarHidden(true)
        withAnimation(XDMotion.spring(reduceMotion, response: 0.5, damping: 0.86)) {
            morphExpanded = true
        }
    }

    private func collapseMorph() {
        // 同上：收起面板不弹跳
        withTransaction(.noAnimation) {
            morphExpanded = false
            morphPlan = nil
            setTabBarHidden(expandedExercise != nil)
        }
    }

    private func startTodayWorkout(_ plan: DailyPlan) {
        guard data.hasFullAccess else {
            showTrialLock = true
            return
        }
        Haptics.tap()
        if let a = data.active {
            if a.isPaused { data.resumeSession() }
            openActive(a)
        } else {
            expandMorph(plan)
        }
    }

    private func activeTitle(_ a: ActiveSession) -> String {
        if a.mode == "cardio" { return a.cardioKind ?? "有氧" }
        return a.exerciseID.flatMap { ExerciseLibrary.byID($0)?.name } ?? "力量训练"
    }

    private var heartStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("实时心率").font(.caption).foregroundColor(.xdSub)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(health.heartRate)")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.xdText)
                            .contentTransition(.numericText(value: Double(health.heartRate)))
                            .animation(.snappy(duration: 0.25), value: health.heartRate)
                        Text("bpm").font(.caption).foregroundColor(.xdSub)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("心率区间").font(.caption).foregroundColor(.xdSub)
                    Text("Zone \(health.hrZone())").font(.headline).foregroundColor(XDTheme.zoneColor(health.hrZone()))
                }
                Divider().frame(height: 36)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("今日热量").font(.caption).foregroundColor(.xdSub)
                    Text(Formatters.kcal(health.activeEnergy))
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundColor(.xdAmber)
                        .contentTransition(.numericText(value: health.activeEnergy))
                        .animation(.snappy(duration: 0.25), value: health.activeEnergy)
                }
            }
            // 心率曲线：手指拖动磁吸到最近采样点（气泡 bpm + 时间），松手 1.5 秒回到实时位置
            HeartRateCurveView(samples: health.hrTrace, tint: .xdAccent, chartHeight: 76)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
        // ⑥ 心率超安全上限：缓慢旋转绿描边 + 呼吸光晕（正常态不渲染）
        .auraGlowBorder(isActive: overSafeLimit, cornerRadius: 18)
    }

    /// 实时心率是否高于本次训练安全上限
    private var overSafeLimit: Bool {
        guard health.heartRate > 0 else { return false }
        let mode = data.active?.mode ?? "strength"
        let range = HeartRateSafety(profile: data.profile).range(for: mode, cardioKind: data.active?.cardioKind)
        return health.heartRate > range.warningHigh
    }

    private var searchBox: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundColor(.xdSub)
            TextField("搜索 \(ExerciseLibrary.all.count) 个动作 / 部位 / 器械", text: $query)
                .foregroundColor(.xdText)
                .textFieldStyle(.plain)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.xdSub)
                }
                .buttonStyle(PressablePlainStyle())
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.xdCard2))
    }

    private var groupChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ExerciseLibrary.bodyParts, id: \.self) { g in
                    Button {
                        group = g
                        Haptics.tap()
                    } label: {
                        Text(g == "全部" ? "全部 \(ExerciseLibrary.all.count)" : g)
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundColor(group == g ? .xdText : .xdSub)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(group == g ? Color.xdRed.opacity(0.88) : Color.xdCard2)
                            )
                            .overlay(
                                Capsule().stroke(group == g ? Color.clear : Color.white.opacity(0.08), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PressablePlainStyle())
                }
            }
            .padding(.vertical, 1)
        }
    }

    // MARK: - 动作库（位于今日训练计划下方）

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(group == "全部" ? "动作库" : "动作库 · \(group)")
                    .font(.title3.bold()).foregroundColor(.xdText)
                Spacer()
                Text("共 \(filtered.count) 个动作")
                    .font(.caption).foregroundColor(.xdSub)
            }

            searchBox
            groupChips

            if filtered.isEmpty {
                Text("没有找到匹配的动作，换个关键词或部位试试。")
                    .font(.subheadline).foregroundColor(.xdSub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            }
            LazyVStack(spacing: 10) {
                ForEach(filtered.indices, id: \.self) { idx in
                    let ex = filtered[idx]
                    let rowKey = "lib-\(ex.id)"
                    Button { openDetail(ex, key: rowKey) } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 14).fill(Color.xdRed.opacity(0.16))
                                Image(systemName: ex.category == "有氧" ? "figure.run" : "dumbbell.fill")
                                    .foregroundColor(.xdRed)
                            }
                            .frame(width: 42, height: 42)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(ex.name).font(.headline).foregroundColor(.xdText)
                                Text(ex.target).font(.caption).foregroundColor(.xdSub)
                            }
                            Spacer()
                            Text(ex.equipment).font(.caption).foregroundColor(.xdAmber)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.xdCard))
                        .tilt3DHighlight(cornerRadius: 16)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                    .matchedIf(!reduceMotion, id: "detail-\(rowKey)", in: detailNS, isSource: detailKey != rowKey)
                    .opacity(expandedExercise != nil && detailKey == rowKey ? 0 : 1)
                    .opacity(libraryShown ? 1 : 0)
                    .offset(y: libraryShown ? 0 : 12)
                    .animation(.spring(response: 0.45, dampingFraction: 0.8).delay(Double(min(idx, 8)) * 0.04),
                               value: libraryShown)
                }
            }
        }
    }

    @ViewBuilder
    private func activeCard(_ a: ActiveSession) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // 点「力量进行中 / 有氧进行中」可直接回到对应训练项目或全屏页
            Button {
                openActive(a)
            } label: {
                HStack(spacing: 6) {
                    Text(a.mode == "cardio" ? "有氧进行中" : "力量进行中")
                        .font(.headline).foregroundColor(.xdText)
                    if a.isPaused {
                        Text("已暂停")
                            .font(.caption2.weight(.heavy))
                            .foregroundColor(.xdAccent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.xdAccent.opacity(0.18)))
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.xdSub)
                    Spacer()
                    Text(a.isPaused ? "暂停中" : Formatters.minutes(a.activeSeconds()))
                        .font(.caption).foregroundColor(.xdSub)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel(a.mode == "cardio" ? "有氧进行中，点按继续查看" : "力量进行中，点按进入当前动作")

            if a.mode == "cardio" {
                let kind = a.cardioKind ?? "跑步"
                Text("\(kind) · \(Formatters.km(a.distanceKM)) · \(Formatters.kcal(a.kcal))")
                    .font(.subheadline).foregroundColor(.xdAmber)
                HStack(spacing: 10) {
                    pauseToggle(a)
                    Button {
                        fullRoute = .cardio(kind)
                    } label: {
                        Label("继续查看", systemImage: "arrow.up.left.and.arrow.down.right")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdBlue))

                    Button {
                        finishCardio()
                        Haptics.success()
                    } label: {
                        Text("结束并记录")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle())
                }
            } else {
                let activeEx = a.exerciseID.flatMap { ExerciseLibrary.byID($0) }
                Text("\(activeEx?.name ?? "当前动作") · 已完成 \(a.setsDone) 组 · \(Formatters.kcal(a.kcal))")
                    .font(.subheadline).foregroundColor(.xdAmber)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.numericText(value: Double(a.setsDone)))
                    .animation(.snappy(duration: 0.25), value: a.setsDone)
                HStack(spacing: 10) {
                    pauseToggle(a)
                    Button {
                        openStrength(a)
                    } label: {
                        Label("继续训练", systemImage: "arrow.up.left.and.arrow.down.right")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdBlue))

                    Button("结束训练") { finishStrength(a) }
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdRed.opacity(0.14)))
    }

    /// 暂停 / 继续按钮（手机与手表共用同一份暂停状态）
    private func pauseToggle(_ a: ActiveSession) -> some View {
        Button {
            if a.isPaused { data.resumeSession() } else { data.pauseSession() }
            Haptics.tap()
        } label: {
            Image(systemName: a.isPaused ? "play.fill" : "pause.fill")
                .font(.system(size: 14, weight: .heavy))
                .foregroundColor(a.isPaused ? .xdAccent : .xdText)
                .frame(width: 38, height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(a.isPaused ? Color.xdAccent.opacity(0.22) : Color.xdCard2)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(a.isPaused ? Color.xdAccent.opacity(0.6) : Color.white.opacity(0.10), lineWidth: 1)
                )
        }
        .buttonStyle(PressablePlainStyle())
        .accessibilityLabel(a.isPaused ? "继续训练" : "暂停训练")
    }

    /// 进入进行中的训练：有氧直接打开全屏页，力量打开当前动作详情页
    private func openActive(_ a: ActiveSession) {
        if a.mode == "cardio" {
            cardioKind = a.cardioKind ?? "跑步"
            fullRoute = .cardio(cardioKind)
        } else {
            openStrength(a)
        }
    }

    /// 进入进行中的力量训练：打开当前动作详情页（保留本次训练已做组数）
    private func openStrength(_ a: ActiveSession) {
        let ex = a.exerciseID.flatMap { ExerciseLibrary.byID($0) }
            ?? data.todayPlan.items.lazy.compactMap { ExerciseLibrary.byID($0.exerciseID) }.first
            ?? ExerciseLibrary.all[0]
        guard expandedExercise == nil, !morphExpanded else { return }
        detailKey = "active-\(ex.id)"
        setTabBarHidden(true)
        withAnimation(XDMotion.spring(reduceMotion, response: 0.42, damping: 0.86)) {
            expandedExercise = ex
        }
    }

    private var cardioSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("有氧训练").font(.title3.bold()).foregroundColor(.xdText)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(["跑步", "爬坡走", "单车", "划船机"], id: \.self) { kind in
                    Button {
                        if locked { showTrialLock = true; return }
                        // 点击后立即开始并打开「有氧进行中」全屏页
                        cardioKind = kind
                        data.startCardio(kind: kind)
                        fullRoute = .cardio(kind)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: locked ? "lock.fill" : cardioIcon(kind))
                            Text(kind)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: locked ? .xdCard2 : .xdBlue))
                    .trialLockDimmed(locked)
                }
            }
            if locked {
                Text(TrialLock.message)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.xdAmber)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func cardioIcon(_ kind: String) -> String {
        switch kind {
        case "跑步": return "figure.run"
        case "爬坡走": return "figure.hiking"
        case "单车": return "figure.outdoor.cycle"
        case "划船机": return "figure.rower"
        default: return "figure.mixed.cardio"
        }
    }

    private func finishCardio() {
        guard let a = data.active, a.mode == "cardio" else { return }
        let kind = a.cardioKind ?? "跑步"
        let elapsed = a.activeSeconds()
        let m = CardioEstimator.metrics(kind: kind, seconds: elapsed, weightKG: data.profile.weight)
        data.updateCardio(distanceKM: m.distanceKM, kcal: m.kcal, avgHR: health.heartRate)
        // 结束前取最新快照写入 Apple 健康
        if let latest = data.active { health.saveWorkout(session: latest) }
        _ = data.finishCardio()
    }

    private func finishStrength(_ a: ActiveSession) {
        health.saveWorkout(session: a)
        data.finishSession()
        Haptics.success()
    }
}
