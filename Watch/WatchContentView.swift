import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject private var data: DataStore
    @State private var selection = 0

    var body: some View {
        // 试用到期不再整机锁死：手表仍可打开查看，训练/呼吸入口会提示需在 iPhone 解锁
        tabs
    }

    private var tabs: some View {
        TabView(selection: $selection) {
            WatchTrainingView()
                .tabItem { Label("训练", systemImage: "dumbbell.fill") }
                .tag(0)
            WatchBreathView()
                .tabItem { Label("呼吸", systemImage: "wind") }
                .tag(1)
            WatchProfileView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
                .tag(2)
        }
        .tint(.xdRed)
        .onAppear {
            // CI 截图用：-wshot train|breath|profile
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-wshot"), i + 1 < args.count {
                switch args[i + 1] {
                case "breath": selection = 1
                case "profile": selection = 2
                default: selection = 0
                }
            }
        }
    }
}
