import SwiftUI

/// 手表根容器：横向分页（左滑/右滑切换）
/// 0 训练控制（首页往右滑进入）→ 1 首页（默认）→ 2 信息概览 → 3 可调速页（重量/次数）→ 4 动作详情 → 5 呼吸 → 6 我的
struct WatchContentView: View {
    @EnvironmentObject private var data: DataStore
    @EnvironmentObject private var health: HealthKitManager
    @EnvironmentObject private var sync: WatchSync

    @State private var page = WatchPage.home
    @State private var showLock = false
    @StateObject private var engine = BreathEngine()

    var body: some View {
        TabView(selection: $page) {
            WatchControlPage(page: $page)
                .tag(WatchPage.control)
            WatchHomePage(page: $page)
                .tag(WatchPage.home)
            WatchOverviewPage(page: $page)
                .tag(WatchPage.overview)
            WatchWeightPage()
                .tag(WatchPage.weight)
            WatchDetailPage()
                .tag(WatchPage.detail)
            Group {
                if data.hasFullAccess {
                    WatchBreathPage(engine: engine, hapticOn: data.hapticOn)
                } else {
                    WatchLockedPage(title: "呼吸", icon: "wind")
                }
            }
            .tag(WatchPage.breath)
            WatchProfileView()
                .tag(WatchPage.profile)
        }
        .tabViewStyle(.page(indexDisplayMode: .automatic))
        .background(WatchRadialBackground())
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
        if page == WatchPage.breath, data.hasFullAccess {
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

    /// CI 截图用：-wshot home|control|controlActive|overview|weight|detail|breath|profile
    private func applyShotArgument() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-wshot"), i + 1 < args.count else { return }
        let shot = args[i + 1]
        let isShot = args.contains("-shot")
        if isShot, health.heartRate == 0 {
            health.heartRate = 128
        }
        switch shot {
        case "control":
            page = WatchPage.control
        case "controlActive":
            // 截图用：模拟一段进行中的训练，验证训练中页信息层级
            if data.active == nil, data.hasFullAccess {
                let ex = WatchWorkout.currentExercise(data: data, pickedID: "")
                data.startStrength(exerciseID: ex.id)
            }
            if data.active?.isPaused == true { data.resumeSession() }
            page = WatchPage.control
        case "overview": page = WatchPage.overview
        case "weight":
            // 截图用：确保有进行中的训练，计时与 +1 组可见
            if data.active == nil, data.hasFullAccess {
                let ex = WatchWorkout.currentExercise(data: data, pickedID: "")
                data.startStrength(exerciseID: ex.id)
            }
            if data.active?.isPaused == true { data.resumeSession() }
            page = WatchPage.weight
        case "detail":
            // 截图用：进行中且暂停（显示「已暂停」），并填一个演示心率
            if data.active == nil, data.hasFullAccess {
                let ex = WatchWorkout.currentExercise(data: data, pickedID: "")
                data.startStrength(exerciseID: ex.id)
            }
            if data.active != nil, data.active?.isPaused == false {
                data.pauseSession()
            }
            if isShot, health.heartRate == 0 {
                health.heartRate = 78
            }
            page = WatchPage.detail
        case "breath": page = WatchPage.breath
        case "profile": page = WatchPage.profile
        default: page = WatchPage.home
        }
    }
}
