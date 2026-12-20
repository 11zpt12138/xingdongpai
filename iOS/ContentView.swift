import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var data: DataStore
    @AppStorage("xd.shot") private var shot: String = ""
    @State private var selection = 0

    /// CI 截图用的单一弹层路由（同一页面只挂一个 sheet，避免多个 .sheet 互相顶掉）
    private enum ShotRoute: Identifiable {
        case exercise(Exercise)
        case breath(BreathMode)
        case paywall

        var id: String {
            switch self {
            case .exercise(let ex): return "ex-\(ex.id)"
            case .breath(let mode): return "breath-\(mode.rawValue)"
            case .paywall: return "paywall"
            }
        }
    }

    @State private var shotRoute: ShotRoute?

    var body: some View {
        Group {
            if data.hasFullAccess {
                tabs
            } else {
                // 试用到期且未购买：整个 App 锁定，仅保留解锁与恢复购买
                TrialEndedView()
            }
        }
        .onAppear(perform: applyShot)
        .sheet(item: $shotRoute) { route in
            switch route {
            case .exercise(let ex):
                TrainDetailView(exercise: ex)
            case .breath(let mode):
                BreathSheetView(mode: mode)
            case .paywall:
                PaywallView()
            }
        }
    }

    private var tabs: some View {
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
    }

    /// CI 截图用：xcrun simctl launch <udid> com.fitduo.xingdongpai -shot training|pose|breath|history|advice|paywall
    private func applyShot() {
        switch shot {
        case "training": selection = 0
        case "pose":
            selection = 0
            if let ex = ExerciseLibrary.byID("bench") { shotRoute = .exercise(ex) }
        case "breath":
            selection = 0
            shotRoute = .breath(.strength)
        case "history": selection = 1
        case "advice": selection = 2
        case "profile": selection = 3
        case "paywall":
            selection = 3
            shotRoute = .paywall
        default: break
        }
    }
}
