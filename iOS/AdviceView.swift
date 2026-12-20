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

    private var recommendations: [Exercise] {
        ExerciseLibrary.recommended(for: data.profile.goal)
    }

    private var planOn: Bool { data.myPlan.on }
    private var todayItems: [PlanItem] { data.myPlan.todayItems() }
    /// 自定义每周计划已开启且今天有安排
    private var hasPlanToday: Bool { planOn && !todayItems.isEmpty }

    private var todayText: String {
        let c = Calendar.current
        let m = c.component(.month, from: Date())
        let d = c.component(.day, from: Date())
        let idx = MyPlan.dayIndex()
        let dow = MYPLAN_DOW.indices.contains(idx) ? MYPLAN_DOW[idx] : ""
        return "\(m)月\(d)日 \(dow)"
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
            Text("结合你的目标与 ACSM 运动指南：新手可先做每周 2–3 次全身训练；有经验后可用推/拉/腿或胸/背/腿三分化，每个肌群每周练 2 次。每次 8–12 次/组，有氧每周累计 150 分钟中等强度。")
                .font(.subheadline).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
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
                        Text("\(todayItems.count) 个动作").font(.caption2).foregroundColor(.xdAmber)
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
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdRed.opacity(0.10)))
                .overlay(
                    RoundedRectangle(cornerRadius: 14).stroke(Color.xdRed.opacity(0.28), lineWidth: 1)
                )
            } else if planOn {
                Text("今天安排休息 · 明天见").font(.subheadline).foregroundColor(.xdSub)
            } else {
                Text("按目标智能推荐：新手可用全身 A/B/C，有经验者可用推/拉/腿或胸/背/腿三分化；在「我的每周计划」里可一键套用这些模板，也可自己排。")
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

    // MARK: - 今日训练计划（推荐动作列表）

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: hasPlanToday ? "bolt.fill" : "flame.fill").foregroundColor(.xdRed)
                Text(hasPlanToday ? "更多推荐动作" : "今日训练计划")
                    .font(.title3.bold()).foregroundColor(.xdText)
                Spacer()
            }
            Text(hasPlanToday
                 ? "\(todayText) · 已完成上面的今日计划后可选加练"
                 : "\(todayText) · 按目标「\(data.profile.goal)」为你安排")
                .font(.caption).foregroundColor(.xdSub)
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(recommendations) { ex in
                Button {
                    route = .detail(ex)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: ex.category == "有氧" ? "figure.run" : "bolt.fill")
                            .foregroundColor(.xdRed)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(ex.name).font(.headline).foregroundColor(.xdText)
                                Text(doseText(ex))
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(.xdAmber)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.xdAmber.opacity(0.14)))
                            }
                            Text(ex.cue).font(.caption).foregroundColor(.xdSub).lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundColor(.xdSub)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.xdCard2))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressablePlainStyle())
            }
        }
    }

    private func doseText(_ ex: Exercise) -> String {
        ex.category == "有氧" ? "20 分钟" : "3 组 × 10 次"
    }

    private var scienceCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("科学依据").font(.headline).foregroundColor(.xdText)
            Text("• 力量训练频率与组次参考 ACSM《Guidelines for Exercise Testing and Prescription》\n• 热量估算采用 MET × 体重(kg) × 0.0175 × 分钟\n• 心率储备区间采用 HRmax ≈ 208 − 0.7 × 年龄")
                .font(.caption).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
    }
}
