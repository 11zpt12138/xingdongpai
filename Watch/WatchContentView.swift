import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject private var data: DataStore
    @State private var selection = 0

    var body: some View {
        Group {
            if data.hasFullAccess {
                tabs
            } else {
                WatchTrialEndedView()
            }
        }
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

/// 试用到期且未购买：手表端同样锁定，需在 iPhone 上解锁专业版。
struct WatchTrialEndedView: View {
    @EnvironmentObject private var data: DataStore

    var body: some View {
        ZStack {
            XDTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.title3)
                        .foregroundColor(.xdRedLite)
                    Text("\(data.trialDays) 天试用已结束")
                        .font(.caption.bold())
                        .foregroundColor(.xdText)
                    Text("请在 iPhone 上解锁专业版")
                        .font(.caption2)
                        .foregroundColor(.xdSub)
                        .multilineTextAlignment(.center)
                    Text("¥2 买断永久使用")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.xdAmber)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
            }
        }
    }
}
