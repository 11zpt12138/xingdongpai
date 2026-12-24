import SwiftUI

struct AdviceView: View {
    @EnvironmentObject var data: DataStore

    private enum Route: Identifiable {
        case plan
        var id: String { "plan" }
    }

    @State private var route: Route?
    @State private var showAllEvidence = false

    private var profile: UserProfile { data.profile }
    private var todayPlan: DailyPlan { data.todayPlan }
    private var heartRateSafety: HeartRateSafety { HeartRateSafety(profile: profile) }
    private var planOn: Bool { data.myPlan.on }
    private var todayItems: [PlanItem] { data.myPlan.todayItems() }
    /// 自定义每周计划已开启且今天有安排
    private var hasPlanToday: Bool { planOn && !todayItems.isEmpty }

    private var todaySets: Int { todayItems.reduce(0) { $0 + $1.sets } }

    private var todayText: String {
        let c = Calendar.current
        let m = c.component(.month, from: Date())
        let d = c.component(.day, from: Date())
        let idx = MyPlan.dayIndex()
        let dow = MYPLAN_DOW.indices.contains(idx) ? MYPLAN_DOW[idx] : ""
        return "\(m)月\(d)日 \(dow)"
    }

    private var shownEvidence: [EvidenceReference] {
        showAllEvidence ? EvidenceBase.all : Array(EvidenceBase.all.prefix(4))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        introCard
                        if !data.hasFullAccess {
                            TrialLockNotice()
                        }
                        ruleCard
                        heartRateCard
                        planCard
                        scienceCard
                    }
                    .padding()
                }
            }
            .navigationTitle("训练建议")
            .sheet(item: $route) { r in
                switch r {
                case .plan:
                    MyPlanView()
                }
            }
        }
    }

    // MARK: - 顶部说明

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("为你推荐 · \(profile.level.rawValue)阶段 · BMI \(todayPlan.bmiValueText) \(todayPlan.bmiCategory)",
                  systemImage: "sparkles")
                .font(.headline).foregroundColor(.xdAmber)
            Text("今日训练计划与明显的「开始锻炼」入口已移到首页顶部（动作库上方）。系统按「训练阶段 × BMI 分级」综合生成计划：阶段决定每周频率、组数、次数与组间休息；BMI 分级调整动作难度、低冲击替换、次数与有氧量。计划第一步始终是先热身，热身完成才进入正式动作。")
                .font(.subheadline).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Image(systemName: "book.closed.fill").foregroundColor(.xdBlue)
                Text("每条建议都标注论文依据，见本页底部「循证依据」")
                    .font(.caption2).foregroundColor(.xdSub)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(XDLevel.l1))
    }

    // MARK: - 阶段 × BMI 推荐规则

    private var ruleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label("三级训练计划 × BMI 推荐规则", systemImage: "slider.horizontal.3")
                    .font(.headline).foregroundColor(.xdText)
                Spacer()
                Text("更新于 2026-12").font(.caption2).foregroundColor(.xdSub)
            }

            // 当前命中
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill").foregroundColor(.xdGreen)
                    Text("今日命中：\(todayPlan.title)")
                        .font(.subheadline.weight(.heavy)).foregroundColor(.xdText)
                    Spacer(minLength: 4)
                    Text("\(todayPlan.items.count) 个动作")
                        .font(.caption2).foregroundColor(.xdAmber)
                }
                Text(todayPlan.recommendationReason)
                    .font(.caption).foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
                Text("热身：\(todayPlan.warmupSummary)")
                    .font(.caption2).foregroundColor(.xdGreen)
                    .fixedSize(horizontal: false, vertical: true)
                Text("有氧：\(cardioLine(todayPlan))")
                    .font(.caption2).foregroundColor(.xdBlue)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(XDLevel.l1))

            Text("三个阶段（决定容量与强度）")
                .font(.caption.weight(.heavy)).foregroundColor(.xdSub)

            ForEach(TrainingLevel.allCases) { level in
                levelRuleRow(level)
            }

            Text("四个 BMI 分级（决定动作替换、次数/休息与有氧量）")
                .font(.caption.weight(.heavy)).foregroundColor(.xdSub)

            ForEach(BMICategory.allCases) { cat in
                bmiRuleRow(cat)
            }

            Text("依据：ACSM 2026 与 Pelland 2026（容量/频率）、Currier 2023 与 Carvalho 2022（负荷/次数）、Singer 2024（组间休息）、Wilson 2025 与 Neves 2026（热身剂量）、Binmahfoz 2025（超重/肥胖力量训练）、WHO 2020（有氧基线）。BMI 分级采用中国成人标准 WS/T 428-2013。")
                .font(.caption2).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(XDLevel.l1))
    }

    private func levelRuleRow(_ level: TrainingLevel) -> some View {
        let on = profile.level == level
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(level.rawValue)
                    .font(.caption.weight(.heavy))
                    .foregroundColor(on ? .xdText : .xdSub)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(on ? XDLevel.l2 : XDLevel.l1))
                Text(level.weeklyText)
                    .font(.caption.weight(.semibold)).foregroundColor(.xdText)
                if on {
                    Text("当前")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundColor(.xdGreen)
                }
            }
            Text(level.prescription)
                .font(.caption2.weight(.semibold)).foregroundColor(.xdAmber)
            Text(level.detail)
                .font(.caption2).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(on ? XDLevel.l2 : XDLevel.l1))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(on ? XDLevel.l3 : Color.clear, lineWidth: 1.2))
    }

    private func bmiRuleRow(_ cat: BMICategory) -> some View {
        let on = profile.bmiCategory == cat
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(cat.rawValue)
                    .font(.caption.weight(.heavy))
                    .foregroundColor(on ? .xdText : .xdSub)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(on ? XDLevel.l2 : XDLevel.l1))
                Text("BMI \(cat.rangeText)")
                    .font(.caption.weight(.bold)).foregroundColor(.xdText)
                if on {
                    Text("当前 \(todayPlan.bmiValueText)")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundColor(.xdBlue)
                }
            }
            Text(cat.adjustment)
                .font(.caption2).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(on ? XDLevel.l2 : XDLevel.l1))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(on ? XDLevel.l3 : Color.clear, lineWidth: 1.2))
    }

    private func cardioLine(_ plan: DailyPlan) -> String {
        guard let c = plan.cardio else { return "今日不安排" }
        return "\(c.exerciseName) · \(c.durationText)"
    }

    // MARK: - 本周训练计划（自定义计划保留，今日推荐在首页）

    // MARK: - 运动安全心率（按性别 / 年龄 / BMI / 阶段 / 运动类型）

    private var heartRateCard: some View {
        let strength = heartRateSafety.range(for: "strength")
        let cardio = heartRateSafety.range(for: "cardio", cardioKind: "跑步 / 快走 / 单车 / 划船")
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("你的运动安全心率", systemImage: "heart.text.square.fill")
                    .font(.headline).foregroundColor(.xdText)
                Spacer()
                Text("实时监测")
                    .font(.caption2.weight(.heavy))
                    .foregroundColor(.xdRed)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(XDLevel.l2))
            }
            Text(heartRateSafety.formulaText)
                .font(.caption.weight(.semibold)).foregroundColor(.xdAmber)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 6) {
                hrRow(title: "力量训练", icon: "dumbbell.fill", range: strength)
                Divider().background(XDLevel.l3)
                hrRow(title: "有氧训练", icon: "figure.run", range: cardio)
            }
            Text("超过安全上限：Apple Watch 连续震动 + 手机 / 手表弹窗提醒；心率回落到上限以下 5 bpm 或点「我知道了」后停止本次提醒（静音 60 秒，若仍超限会再次提醒）。滑动测量有误差，若伴胸闷、胸痛、头晕、心悸请立即停止并就医。")
                .font(.caption2).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
            Text("依据：Tanaka 2001（男性 208 − 0.7 × 年龄）、Gulati 2010（女性 206 − 0.88 × 年龄）、ACSM 强度分级（中等 64–76%、较剧烈 77–95% HRmax）、Pinet 2008（超重 / 肥胖者强度上限更保守）。")
                .font(.system(size: 10)).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(XDLevel.l1))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(XDLevel.l3, lineWidth: 1))
    }

    private func hrRow(title: String, icon: String, range: HeartRateSafety.SafeRange) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Image(systemName: icon).foregroundColor(.xdRed).frame(width: 18)
                Text(title).font(.subheadline.weight(.heavy)).foregroundColor(.xdText)
                Spacer()
                Text(range.rangeText)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.xdGreen)
            }
            Text("安全上限 \(range.warningHigh) bpm · 危险线 \(range.criticalHigh) bpm · \(range.adjustmentNote)")
                .font(.caption2).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("本周训练计划", systemImage: "calendar")
                    .font(.headline).foregroundColor(.xdText)
                Spacer()
                if planOn {
                    Text("我的计划").font(.caption2).foregroundColor(.xdRed)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(XDLevel.l2))
                }
            }

            if hasPlanToday {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill").foregroundColor(.xdRed)
                        Text("今日自定义计划").font(.subheadline.weight(.heavy)).foregroundColor(.xdText)
                        Text(todayText).font(.caption2).foregroundColor(.xdSub)
                        Spacer()
                        Text("\(todayItems.count) 个动作 · \(todaySets) 组")
                            .font(.caption2).foregroundColor(.xdAmber)
                    }

                    ForEach(Array(todayItems.enumerated()), id: \.offset) { idx, item in
                        if let ex = ExerciseLibrary.byID(item.exerciseID) {
                            HStack(spacing: 10) {
                                Text("\(idx + 1)")
                                    .font(.caption.weight(.heavy))
                                    .foregroundColor(.xdRed)
                                    .frame(width: 22, height: 22)
                                    .background(Circle().fill(XDLevel.l2))
                                Text(ex.name)
                                    .font(.headline)
                                    .foregroundColor(.xdText)
                                Spacer()
                                Text("\(item.sets) 组 × \(item.reps) 次")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(.xdAmber)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 12).fill(XDLevel.l1))
                        }
                    }

                    Text("按自己的目标调整：在「编辑我的计划」里可改动作、组数与次数；系统推荐的今日计划在首页顶部，可随时点「开始锻炼」从热身开始。")
                        .font(.caption2).foregroundColor(.xdSub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(XDLevel.l2))
                .overlay(
                    RoundedRectangle(cornerRadius: 14).stroke(XDLevel.l3, lineWidth: 1)
                )
            } else if planOn {
                VStack(alignment: .leading, spacing: 4) {
                    Text("今天安排休息 · 明天见").font(.subheadline).foregroundColor(.xdSub)
                    Text("休息也是计划的一部分；想动一动，可回首页按系统推荐从热身开始。")
                        .font(.caption2).foregroundColor(.xdSub)
                }
            } else {
                Text("还没有固定计划？首页顶部已按你的「\(profile.level.rawValue)阶段 × BMI \(todayPlan.bmiValueText) \(todayPlan.bmiCategory)」生成今日训练计划，点绿色「开始锻炼」即可。也可以一键套用推 / 拉 / 腿、胸 / 背 / 腿三分化、上 / 下肢 4 练或全身 A/B/C，再逐天微调。")
                    .font(.subheadline).foregroundColor(.xdSub).fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Button { route = .plan } label: {
                    Label(planOn ? "编辑我的计划" : "添加每周计划 · 三分化模板",
                          systemImage: planOn ? "square.and.pencil" : "plus.circle.fill")
                        .font(.subheadline)
                }
                .buttonStyle(JellyButtonStyle(tint: XDLevel.l2))

                if planOn {
                    Button { data.setPlanOn(false) } label: {
                        Text("暂停 · 用推荐").font(.subheadline).foregroundColor(.xdSub)
                    }
                    .buttonStyle(PressablePlainStyle())
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(XDLevel.l1))
    }

    // MARK: - 循证依据

    private var scienceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label("循证依据", systemImage: "book.closed.fill")
                    .font(.headline).foregroundColor(.xdText)
                Spacer()
                Text("更新于 2026-12").font(.caption2).foregroundColor(.xdSub)
            }
            Text("训练建议、三阶段处方、BMI 调整与热身流程来自以下同行评议论文与现行指南，全部可点「原文」核验。每条都写明研究结论与适用边界；新研究出现后会更新。")
                .font(.caption).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(shownEvidence) { ref in
                evidenceRow(ref)
            }

            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showAllEvidence.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: showAllEvidence ? "chevron.up.circle.fill" : "plus.circle.fill")
                    Text(showAllEvidence ? "收起文献" : "查看全部 \(EvidenceBase.all.count) 篇文献")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellyButtonStyle(tint: XDLevel.l2))

            VStack(alignment: .leading, spacing: 4) {
                Text("适用边界").font(.caption.weight(.bold)).foregroundColor(.xdAmber)
                Text("研究对象以健康成人为主，多数试验持续 6–12 周；个体对训练量、动作与恢复的反应差异很大。计划是通用起点，不是医疗建议；如有疼痛、伤病、孕期或慢性病，请先咨询医生或康复师。")
                    .font(.caption2).foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(XDLevel.l1))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(XDLevel.l1))
    }

    private func evidenceRow(_ ref: EvidenceReference) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(ref.tag)
                    .font(.caption2.weight(.heavy))
                    .foregroundColor(.xdRed)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(XDLevel.l2))
                Text(ref.source).font(.caption2).foregroundColor(.xdSub)
                Spacer(minLength: 4)
                if let url = URL(string: ref.link) {
                    Link(destination: url) {
                        HStack(spacing: 2) {
                            Text("原文")
                            Image(systemName: "arrow.up.right.square")
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.xdBlue)
                    }
                }
            }
            Text(ref.finding)
                .font(.caption).foregroundColor(.xdText)
                .fixedSize(horizontal: false, vertical: true)
            Text("→ \(ref.application)")
                .font(.caption).foregroundColor(.xdAmber)
                .fixedSize(horizontal: false, vertical: true)
            Text(ref.citation + (ref.pmid.map { " PMID: \($0)." } ?? ""))
                .font(.system(size: 10))
                .foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(XDLevel.l1))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(XDLevel.l3, lineWidth: 1))
    }
}
