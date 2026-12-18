import SwiftUI

struct TrainDetailView: View {
    let exercise: Exercise
    @Binding var breathMode: BreathMode
    @Binding var showBreath: Bool

    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager

    @State private var reps = 10
    @State private var weight: Double = 20
    @State private var phase = 0
    @State private var timer: Timer?

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 22).fill(Color.xdCard)
                            StickFigureView(equipment: exercise.equipment, phase: phase)
                                .padding(20)
                        }
                        .frame(height: 230)

                        VStack(alignment: .leading, spacing: 8) {
                            Label("动作要点", systemImage: "checkmark.seal.fill")
                                .font(.headline).foregroundColor(.xdAmber)
                            Text(exercise.cue)
                                .font(.system(.title3, design: .rounded).weight(.semibold))
                                .foregroundColor(.xdText)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))

                        Button {
                            breathMode = exercise.category == "有氧" ? .cardio : .strength
                            showBreath = true
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("呼吸引导").font(.headline)
                                    Text(exercise.breath).font(.caption).foregroundColor(.xdText.opacity(0.8))
                                }
                                Spacer()
                                Image(systemName: "wind")
                            }
                            .padding(.horizontal, 16)
                        }
                        .buttonStyle(JellyButtonStyle(tint: .xdIndigo))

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
                            Label("实时心率 \(health.heartRate)", systemImage: "heart.fill")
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
        }
        .onAppear {
            data.startStrength(exerciseID: exercise.id)
            timer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { _ in
                phase += 1
            }
            RunLoop.main.add(timer!, forMode: .common)
        }
        .onDisappear { timer?.invalidate() }
    }
}
