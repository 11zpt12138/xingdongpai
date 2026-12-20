import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var data: DataStore
    @AppStorage("xd.shot") private var shot: String = ""
    @State private var selection = 0
    @State private var shotExercise: Exercise?
    @State private var showShotBreath = false
    @State private var breathMode: BreathMode = .strength

    var body: some View {
        TabView(selection: $selection) {
            TrainingView()
                .tabItem { Label("训练", systemImage: "dumbbell.fill") }
                .tag(0)
            Group {
                if data.hasFullAccess {
                    HistoryView()
                } else {
                    ProLockedView(feature: "记录", icon: "chart.bar.fill")
                }
            }
            .tabItem { Label("记录", systemImage: "chart.bar.fill") }
            .tag(1)

            Group {
                if data.hasFullAccess {
                    AdviceView()
                } else {
                    ProLockedView(feature: "建议", icon: "sparkles")
                }
            }
            .tabItem { Label("建议", systemImage: "sparkles") }
            .tag(2)
            ProfileView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
                .tag(3)
        }
        .tint(.xdRed)
        .onAppear(perform: applyShot)
        .sheet(item: $shotExercise) { ex in
            TrainDetailView(exercise: ex, breathMode: $breathMode, showBreath: $showShotBreath)
        }
        .sheet(isPresented: $showShotBreath) {
            BreathSheetView(mode: breathMode)
        }
    }

    /// CI 截图用：xcrun simctl launch <udid> com.fitduo.xingdongpai -shot training|pose|breath|history|advice|profile|paywall
    private func applyShot() {
        switch shot {
        case "training": selection = 0
        case "pose":
            selection = 0
            shotExercise = ExerciseLibrary.byID("bench")
        case "breath":
            selection = 0
            breathMode = .strength
            showShotBreath = true
        case "history": selection = 1
        case "advice": selection = 2
        case "profile", "paywall": selection = 3
        default: break
        }
    }
}
