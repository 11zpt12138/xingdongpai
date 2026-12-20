import SwiftUI

struct TrainDetailView: View {
    let exercise: Exercise
    @Binding var breathMode: BreathMode
    @Binding var showBreath: Bool

    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager

    @State private var reps = 10
    @State private var weight: Double = 20
    @State private var showPaywall = false

    private var cues: [String] { exercise.cueList }

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        // 动作要点卡（替代火柴人）：文字为主体，黑红玻璃质感
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.seal.fill")
                                Text("动作要点")
                                Text("· \(exercise.name)")
                                    .foregroundColor(.xdSub)
                                Spacer()
                                Text(exercise.equipment)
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

                        Button {
                            if data.hasFullAccess {
                                breathMode = exercise.category == "有氧" ? .cardio : .strength
                                showBreath = true
                            } else {
                                showPaywall = true
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("呼吸引导").font(.headline)
                                    Text(exercise.breath).font(.caption).foregroundColor(.xdText.opacity(0.8))
                                }
                                Spacer()
                                Image(systemName: data.hasFullAccess ? "wind" : "lock.fill")
                            }
                            .padding(.horizontal, 16)
                        }
                        .buttonStyle(JellyButtonStyle(tint: .xdBlue))

                        VStack(spacing: 12) {
                            Stepper("每组次数  \(reps)", value: $reps, in: 1...50)
                                .foregroundColor(.xdText)
                            Stepper("重量  \(Int(weight)) kg", value: $weight, in: 0...200, step: 2.5)
                                .foregroundColor(.xdText)
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard2))

                        HStack(spacing: 12) {
                            Button {
                                if data.active == nil { data.startStrength(exerciseID: exercise.id) }
                                data.addSet(exerciseID: exercise.id, reps: reps, weight: weight)
                                Haptics.success()
                            } label: {
                                HStack { Image(systemName: "plus.circle.fill"); Text("+1 组") }
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(JellyButtonStyle())

                            Button {
                                data.finishSession()
                            } label: {
                                Text("完成")
                                    .frame(maxWidth: 100)
                            }
                            .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                        }

                        HStack {
                            Label("实时心率 \(health.heartRate > 0 ? "\(health.heartRate)" : "--")", systemImage: "heart.fill")
                            Spacer()
                            Label("目标 \(exercise.target)", systemImage: "target")
                        }
                        .font(.caption)
                        .foregroundColor(.xdSub)
                    }
                    .padding()
                }
            }
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
        .onAppear {
            data.startStrength(exerciseID: exercise.id)
        }
    }
}
