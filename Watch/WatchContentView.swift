import SwiftUI

/// 手表根容器：横向分页（左滑/右滑切换）
/// 0 首页（图 2）→ 1 训练控制（图 1）→ 2 信息概览（图 3）→ 3 训练详情 → 4 呼吸 → 5 我的
struct WatchContentView: View {
    @EnvironmentObject private var data: DataStore
    @EnvironmentObject private var health: HealthKitManager
    @EnvironmentObject private var sync: WatchSync

    @State private var page = 0
    @State private var showLock = false
    @StateObject private var engine = BreathEngine()

    var body: some View {
        TabView(selection: $page) {
            WatchHomePage(page: $page)
                .tag(0)
            WatchControlPage(page: $page)
                .tag(1)
            WatchOverviewPage(page: $page)
                .tag(2)
            WatchDetailPage()
                .tag(3)
            Group {
                if data.hasFullAccess {
                    WatchBreathPage(engine: engine, hapticOn: data.hapticOn)
                } else {
                    WatchLockedPage(title: "呼吸", icon: "wind")
                }
            }
            .tag(4)
            WatchProfileView()
                .tag(5)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(Color.black.ignoresSafeArea())
        .heartRateAlert()
        .trialLockAlert($showLock, detail: WatchLock.detail)
        .onAppear {
            applyShotArgument()
            syncEngine()
        }
        .onChange(of: page) { _, _ in
            syncEngine()
        }
        .onChange(of: data.active != nil) { _, _ in
            syncEngine()
        }
        .onDisappear {
            engine.stop()
            WatchRuntimeSession.shared.stop()
        }
    }

    private var breathMode: BreathMode {
        if let a = data.active, a.mode == "cardio" { return .cardio }
        return .strength
    }

    private func syncEngine() {
        if page == 4, data.hasFullAccess {
            // 呼吸页显示期间申请延长运行时：息屏 / 落腕后仍按节拍震动
            WatchRuntimeSession.shared.start()
            engine.onInhale = {
                if data.hapticOn { Haptics.inhale() }
            }
            if !engine.running {
                engine.start(mode: breathMode)
            }
        } else {
            engine.stop()
            WatchRuntimeSession.shared.stop()
        }
    }

    /// CI 截图用：-wshot home|control|overview|detail|breath|profile（兼容旧参数 train）
    private func applyShotArgument() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-wshot"), i + 1 < args.count else { return }
        switch args[i + 1] {
        case "control": page = 1
        case "overview": page = 2
        case "detail": page = 3
        case "breath": page = 4
        case "profile": page = 5
        default: page = 0
        }
    }
}
