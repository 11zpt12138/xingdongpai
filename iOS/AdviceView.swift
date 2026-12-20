import SwiftUI

struct AdviceView: View {
    @EnvironmentObject var data: DataStore
    @State private var selected: Exercise?
    @State private var showBreath = false
    @State private var breathMode: BreathMode = .strength
    @State private var showPlan = false

    private var recommendations: [Exercise] {
        ExerciseLibrary.recommended(for: data.profile.goal)
    }

    private var planOn: Bool { data.myPlan.on }
    private var todayItems: [PlanItem] { data.myPlan.todayItems() }

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("为你推荐 · \(data.profile.goal)", systemImage: "sparkles")
                                .font(.headline).foregroundColor(.xdAmber)
                            Text("结合你的目标与 ACSM 运动指南：每周 2–3 次全身力量训练，每次 8–12 次/组、1–3 组；有氧每周累计 150 分钟中等强度。")
                                .font(.subheadline).foregroundColor(.xdSub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))

                        planCard

                        ForEach(recommendations) { ex in
                            Button { selected = ex } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "bolt.fill").foregroundColor(.xdRed)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(ex.name).font(.headline).foregroundColor(.xdText)
                                        Text(ex.cue).font(.caption).foregroundColor(.xdSub).lineLimit(2)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundColor(.xdSub)
                                }
                                .padding(14)
                                .background(RoundedRectangle(cornerRadius: 16).fill(Color.xdCard2))
                            }
                            .buttonStyle(JellyButtonStyle(tint: .xdCard))
                        }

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
                    .padding()
                }
            }
            .navigationTitle("训练建议")
            .sheet(item: $selected) { ex in
                TrainDetailView(exercise: ex, breathMode: $breathMode, showBreath: $showBreath)
            }
            .sheet(isPresented: $showBreath) { BreathSheetView(mode: breathMode) }
            .sheet(isPresented: $showPlan) { MyPlanView() }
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
                        .background(Capsule().fill(Color.xdRed.opacity(0.14)))
                }
            }

            if planOn && !todayItems.isEmpty {
                Text(data.myPlan.todayTitle()).font(.subheadline.weight(.semibold)).foregroundColor(.xdText)
                ForEach(todayItems, id: \.self) { item in
                    if let ex = ExerciseLibrary.byID(item.exerciseID) {
                        HStack {
                            Text(ex.name).font(.caption).foregroundColor(.xdText)
                            Spacer()
                            Text("\(item.sets)×\(item.reps)").font(.caption).foregroundColor(.xdAmber)
                        }
                    }
                }
            } else if planOn {
                Text("今天安排休息 · 明天见").font(.caption).foregroundColor(.xdSub)
            } else {
                Text("按目标智能推荐：新手每周 2–3 次全身；有经验者推拉腿分化。你也可以自己排每周计划。")
                    .font(.subheadline).foregroundColor(.xdSub).fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Button { showPlan = true } label: {
                    Label(planOn ? "编辑我的计划" : "添加自己的每周训练计划", systemImage: planOn ? "square.and.pencil" : "plus.circle.fill")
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
}
