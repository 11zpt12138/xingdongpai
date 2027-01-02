import SwiftUI

extension Notification.Name {
    /// 悬浮玻璃底栏绿色 FAB：通知训练首页立刻开始今日训练
    static let frStartWorkoutRequested = Notification.Name("fr.startWorkoutRequested")
}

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

    private let tabItems: [(title: String, icon: String)] = [
        ("训练", "dumbbell.fill"),
        ("计划", "calendar.day.timeline.left"),
        ("数据", "chart.bar.fill"),
        ("我的", "person.crop.circle.fill")
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            // 冷启动直接停在训练 tab（selection 默认 0）
            tabs
            floatingTabBar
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
                .toolbar(.hidden, for: .tabBar)
            HistoryView()
                .tabItem { Label("记录", systemImage: "chart.bar.fill") }
                .tag(1)
                .toolbar(.hidden, for: .tabBar)
            AdviceView()
                .tabItem { Label("建议", systemImage: "sparkles") }
                .tag(2)
                .toolbar(.hidden, for: .tabBar)
            ProfileView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
                .tag(3)
                .toolbar(.hidden, for: .tabBar)
        }
        .tint(.xdGreen)
    }

    /// 底部悬浮玻璃胶囊 tab + 右端唯一绿色 FAB
    private var floatingTabBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(tabItems.enumerated()), id: \.offset) { idx, tab in
                Button {
                    selection = idx
                    Haptics.tap()
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 15, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundColor(selection == idx ? .xdText : .xdText3)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressablePlainStyle())
                .accessibilityLabel(tab.title)
            }
            Button {
                selection = 0
                Haptics.tap()
                NotificationCenter.default.post(name: .frStartWorkoutRequested, object: nil)
            } label: {
                Circle()
                    .fill(Color.xdGreen)
                    .frame(width: 46, height: 46)
                    .overlay(
                        Image(systemName: "play.fill")
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundColor(.white)
                            .offset(x: 1)
                    )
                    .shadow(color: Color.xdGreen.opacity(0.30), radius: 14, y: 6)
            }
            .buttonStyle(PressablePlainStyle())
            .padding(.leading, 6)
            .padding(.trailing, 4)
            .accessibilityLabel("开始训练")
        }
        .padding(.horizontal, 6)
        .frame(height: 64)
        .background(
            ZStack {
                Capsule(style: .continuous).fill(Color(hex: 0x121413).opacity(0.62))
                Capsule(style: .continuous).fill(.ultraThinMaterial)
            }
        )
        .overlay(
            Capsule(style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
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
