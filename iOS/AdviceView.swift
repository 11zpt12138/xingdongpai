import SwiftUI

struct AdviceView: View {
    @EnvironmentObject var data: DataStore

    /// 一个 sheet 入口承载「动作详情 / 编辑我的计划」，避免多个 .sheet 互相冲突导致点了没反应
    private enum Route: Identifiable {
        case detail(Exercise)
        case plan

        var id: String {
            switch self {
            case .detail(let ex): return "detail-\(ex.id)"
            case .plan: return "plan"
            }
        }
    }

    @State private var route: Route?
    @State private var showAllEvidence = false

    private var todayPlan: DailyPlan {
        EvidencePlanner.today(for: data.profile.goal)
    }

    private var planOn: Bool { data.myPlan.on }
    private var todayItems: [PlanItem] { data.myPlan.todayItems() }
    /// 自定义每周计划已开启且今天有安排
    private var hasPlanToday: Bool { planOn && !todayItems.isEmpty }

    /// 自定义计划已显示在卡片里时，下方只给 3 个加练 / 替代动作；否则显示完整今日计划
    private var visibleDoses: [PlanExerciseDose] {
        hasPlanToday ? Array(todayPlan.items.prefix(3)) : todayPlan.items
    }

    private var todaySets: Int { todayItems.reduce(0) { $0 + $1.sets } }
    private var visibleSets: Int { visibleDoses.reduce(0) { $0 + $1.sets } }

    private var todayText: String {
        let c = Calendar.current
        let m = c.component(.month, from: Date())
        let d = c.component(.day, from: Date())
        let idx = MyPlan.dayIndex()
        let dow = MYPLAN_DOW.indices.contains(idx) ? MYPLAN_DOW[idx] : ""
        return "\(m)月\(d)日 \(dow)"
    }

    private var todaySubtitle: String {
        if hasPlanToday {
            return "\(todayText) · 上面的自定义计划完成后，可按体力从下面选 1–3 个加练或替换动作"
        }
        if planOn && todayItems.isEmpty {
            return "\(todayText) · 自定义计划今天安排休息；休息也是恢复的一部分。以下是可选的循证推荐，想练再练"
        }
        return "\(todayText) · 目标「\(data.profile.goal)」· \(todayPlan.subtitle)"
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
                        planCard
                        todaySection
                        scienceCard
                    }
                    .padding()
                }
            }
            .navigationTitle("训练建议")
            .sheet(item: $route) { r in
                switch r {
                case .detail(let ex):
                    TrainDetailView(exercise: ex)
                case .plan:
                    MyPlanView()
                }
            }
        }
    }

    // MARK: - 顶部说明

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("为你推荐 · \(data.profile.goal)", systemImage: "sparkles")
                .font(.headline).foregroundColor(.xdAmber)
            Text("按 2026 年 ACSM 立场声明与最新荟萃分析排计划：增肌先把每肌群每周总组数做到 10–20 组；力量目标让每肌群每周练 ≥2 次。每组 6–12 次为主、全幅度、复合动作放前面，组间休 90–180 秒；不必每组力竭，保留 1–2 次余力更容易坚持。")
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
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
    }

    // MARK: - 本周训练计划（含今日训练计划）

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("本周训练计划", systemImage: "calendar")
                    .font(.headline).foregroundColor(.xdText)
                Spacer()
                if planOn {
                    Text("我的计划").font(.caption2).foregroundColor(.xdRed)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Color.xdRed.opacity(0.14)))
                }
            }

            if hasPlanToday {
                // 今日训练计划：醒目标出日期与每个动作的组数×次数，点动作可看详情
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill").foregroundColor(.xdRed)
                        Text("今日训练计划").font(.subheadline.weight(.heavy)).foregroundColor(.xdText)
                        Text(todayText).font(.caption2).foregroundColor(.xdSub)
                        Spacer()
                        Text("\(todayItems.count) 个动作 · \(todaySets) 组")
                            .font(.caption2).foregroundColor(.xdAmber)
                    }

                    ForEach(Array(todayItems.enumerated()), id: \.offset) { idx, item in
                        if let ex = ExerciseLibrary.byID(item.exerciseID) {
                            Button {
                                route = .detail(ex)
                            } label: {
                                HStack(spacing: 10) {
                                    Text("\(idx + 1)")
                                        .font(.caption.weight(.heavy))
                                        .foregroundColor(.xdRed)
                                        .frame(width: 22, height: 22)
                                        .background(Circle().fill(Color.xdRed.opacity(0.16)))
                                    Text(ex.name)
                                        .font(.headline)
                                        .foregroundColor(.xdText)
                                    Spacer()
                                    Text("\(item.sets) 组 × \(item.reps) 次")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundColor(.xdAmber)
                                    Image(systemName: "chevron.right")
                                        .font(.caption2)
                                        .foregroundColor(.xdSub)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.xdCard2))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressablePlainStyle())
                        }
                    }

                    Text("按自己的目标调整：在「编辑我的计划」里可改动作、组数与次数；想换成循证模板，点下方按钮。")
                        .font(.caption2).foregroundColor(.xdSub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdRed.opacity(0.10)))
                .overlay(
                    RoundedRectangle(cornerRadius: 14).stroke(Color.xdRed.opacity(0.28), lineWidth: 1)
                )
            } else if planOn {
                VStack(alignment: .leading, spacing: 4) {
                    Text("今天安排休息 · 明天见").font(.subheadline).foregroundColor(.xdSub)
                    Text("休息也是计划的一部分；想动一动，可看下方今日推荐。")
                        .font(.caption2).foregroundColor(.xdSub)
                }
            } else {
                Text("还没有固定计划？先用下方「今日训练计划」开始；也可以一键套用推 / 拉 / 腿、胸 / 背 / 腿三分化、上 / 下肢 4 练或新手全身 A/B/C，再逐天微调。")
                    .font(.subheadline).foregroundColor(.xdSub).fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Button { route = .plan } label: {
                    Label(planOn ? "编辑我的计划" : "添加每周计划 · 三分化模板",
                          systemImage: planOn ? "square.and.pencil" : "plus.circle.fill")
                        .font(.subheadline)
                }
                .buttonStyle(JellyButtonStyle(tint: .xdCard2))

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
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
    }

    // MARK: - 今日训练计划（或自定义计划后的加练推荐）

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: hasPlanToday ? "plus.circle.fill" : "flame.fill")
                    .foregroundColor(.xdRed)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(hasPlanToday ? "加练与替代动作" : "今日训练计划")
                        .font(.title3.bold()).foregroundColor(.xdText)
                    Text("\(todayPlan.title) · \(todayPlan.focus)")
                        .font(.subheadline.weight(.bold)).foregroundColor(.xdAmber)
                }
                Spacer(minLength: 6)
                Text("\(visibleDoses.count) 个动作 · \(visibleSets) 组")
                    .font(.caption2).foregroundColor(.xdSub)
                    .padding(.top, 4)
            }

            Text(todaySubtitle)
                .font(.caption).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)

            // 一眼能看到今天遵循的处方原则
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    evidenceChip("每肌群 10–20 组/周")
                    evidenceChip("6–12 次为主")
                    evidenceChip("全幅度")
                    evidenceChip("组间 90–180 秒")
                    evidenceChip("保留 1–2 次余力")
                }
            }

            ForEach(visibleDoses) { item in
                if let ex = ExerciseLibrary.byID(item.exerciseID) {
                    exerciseCard(item, ex)
                }
            }

            if !hasPlanToday, let cardio = todayPlan.cardio {
                cardioCard(cardio)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "book.closed.fill").foregroundColor(.xdBlue)
                    Text(hasPlanToday ? "备选动作依据：\(todayPlan.evidenceTags)" : "今日计划依据：\(todayPlan.evidenceTags)")
                        .font(.caption2.weight(.semibold)).foregroundColor(.xdText)
                }
                Text(todayPlan.volumeNote)
                    .font(.caption2).foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
                Text("进阶规则：\(todayPlan.progressionNote)")
                    .font(.caption2).foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
                Text("每篇论文的结论、引用与适用边界见下方「循证依据」。")
                    .font(.caption2).foregroundColor(.xdSub)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard2))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
    }

    private func evidenceChip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundColor(.xdText)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.xdRed.opacity(0.20)))
            .overlay(Capsule().stroke(Color.xdRed.opacity(0.32), lineWidth: 1))
    }

    private func exerciseCard(_ item: PlanExerciseDose, _ ex: Exercise) -> some View {
        Button {
            route = .detail(ex)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    Text(ex.name).font(.headline).foregroundColor(.xdText)
                    Spacer(minLength: 6)
                    Text(item.doseText)
                        .font(.caption.weight(.heavy))
                        .foregroundColor(.xdAmber)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.xdAmber.opacity(0.14)))
                }
                HStack(spacing: 6) {
                    Image(systemName: ex.category == "有氧" ? "figure.run" : "dumbbell.fill")
                        .font(.caption2).foregroundColor(.xdRed)
                    Text("\(ex.target) · \(ex.equipment)")
                        .font(.caption2).foregroundColor(.xdSub).lineLimit(1)
                }
                Text(item.note)
                    .font(.caption).foregroundColor(.xdText.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 4) {
                    Image(systemName: "timer").font(.caption2)
                    Text("组间休息 \(item.rest)").font(.caption2)
                    Spacer()
                    Text("看动作要点").font(.caption2)
                    Image(systemName: "chevron.right").font(.caption2)
                }
                .foregroundColor(.xdSub)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard2))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.06), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressablePlainStyle())
    }

    @ViewBuilder
    private func cardioCard(_ cardio: PlanCardioDose) -> some View {
        if let ex = ExerciseLibrary.byName(cardio.exerciseName) {
            Button {
                route = .detail(ex)
            } label: {
                cardioContent(cardio)
            }
            .buttonStyle(PressablePlainStyle())
        } else {
            cardioContent(cardio)
        }
    }

    private func cardioContent(_ cardio: PlanCardioDose) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "figure.run").foregroundColor(.xdBlue)
                    Text("有氧 · \(cardio.exerciseName)").font(.headline).foregroundColor(.xdText)
                }
                Spacer(minLength: 6)
                Text(cardio.durationText)
                    .font(.caption.weight(.heavy))
                    .foregroundColor(.xdBlue)
                    .multilineTextAlignment(.trailing)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(Color.xdBlue.opacity(0.14)))
            }
            Text(cardio.note)
                .font(.caption).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
            HStack(spacing: 4) {
                Spacer()
                Text("看动作要点").font(.caption2)
                Image(systemName: "chevron.right").font(.caption2)
            }
            .foregroundColor(.xdSub)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdBlue.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.xdBlue.opacity(0.26), lineWidth: 1))
        .contentShape(Rectangle())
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
            Text("训练建议与今日计划来自以下同行评议论文与现行指南，全部可点「原文」核验。每条都写明研究结论与适用边界；新研究出现后会更新。")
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
            .buttonStyle(JellyButtonStyle(tint: .xdCard2))

            VStack(alignment: .leading, spacing: 4) {
                Text("适用边界").font(.caption.weight(.bold)).foregroundColor(.xdAmber)
                Text("研究对象以健康成人为主，多数试验持续 6–12 周；个体对训练量、动作与恢复的反应差异很大。计划是通用起点，不是医疗建议；如有疼痛、伤病、孕期或慢性病，请先咨询医生或康复师。")
                    .font(.caption2).foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard2))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
    }

    private func evidenceRow(_ ref: EvidenceReference) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(ref.tag)
                    .font(.caption2.weight(.heavy))
                    .foregroundColor(.xdRed)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(Color.xdRed.opacity(0.14)))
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
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard2))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }
}
