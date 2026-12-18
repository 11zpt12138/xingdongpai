import SwiftUI

struct WatchTrainingView: View {
    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    @EnvironmentObject var sync: WatchSync

    @State private var showBreath = false
    @State private var reps = 10
    @State private var weight: Double = 20

    private var current: Exercise {
        if let id = data.active?.exerciseID, let ex = ExerciseLibrary.byID(id) { return ex }
        return ExerciseLibrary.all[0]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    HStack {
                        Label("\(health.heartRate)", systemImage: "heart.fill")
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .foregroundColor(XDTheme.zoneColor(health.hrZone()))
                        Spacer()
                        Circle().fill(sync.isReachable ? Color.green : Color.xdSub).frame(width: 6, height: 6)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(current.name).font(.headline).foregroundColor(.xdText)
                        Text(current.cue).font(.caption2).foregroundColor(.xdSub).lineLimit(3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.xdCard))

                    Button {
                        data.startStrength(exerciseID: current.id)
                        data.addSet(exerciseID: current.id, reps: reps, weight: weight)
                        Haptics.success()
                    } label: {
                        HStack { Image(systemName: "plus.circle.fill"); Text("+1 组") }
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle())

                    Button {
                        showBreath = true
                    } label: {
                        HStack { Image(systemName: "wind"); Text("呼吸引导") }
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdIndigo))

                    if let a = data.active {
                        Text("\(a.setsDone) 组 · \(Formatters.kcal(a.kcal))")
                            .font(.caption2).foregroundColor(.xdAmber)
                    }
                }
                .padding(.vertical, 4)
            }
            .navigationTitle("训练")
            .sheet(isPresented: $showBreath) {
                BreathSheetView(mode: current.category == "有氧" ? .cardio : .strength, hapticsEnabled: true)
            }
        }
    }
}
