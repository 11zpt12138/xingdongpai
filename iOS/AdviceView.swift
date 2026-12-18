import SwiftUI

struct AdviceView: View {
    @EnvironmentObject var data: DataStore
    @State private var selected: Exercise?
    @State private var showBreath = false
    @State private var breathMode: BreathMode = .strength

    private var recommendations: [Exercise] {
        ExerciseLibrary.recommended(for: data.profile.goal)
    }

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
        }
    }
}
