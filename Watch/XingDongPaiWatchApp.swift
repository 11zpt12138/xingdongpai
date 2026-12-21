import SwiftUI

@main
struct XingDongPaiWatchApp: App {
    @StateObject private var data = DataStore()
    @StateObject private var health = HealthKitManager()
    @StateObject private var sync = WatchSync.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            WatchContentView()
                .environmentObject(data)
                .environmentObject(health)
                .environmentObject(sync)
                .preferredColorScheme(.dark)
                .onAppear {
                    sync.bind(data)
                    health.configure(age: data.profile.age)
                    health.authorize()
                    // 训练进行中：在手表上启动 HKWorkoutSession，实时采集心率并同步到 iPhone
                    health.setLiveWorkout(active: data.hasFullAccess ? data.active : nil)
                }
                .onChange(of: data.active) { _, active in
                    health.setLiveWorkout(active: data.hasFullAccess ? active : nil)
                }
                .onChange(of: data.hasFullAccess) { _, allowed in
                    health.setLiveWorkout(active: allowed ? data.active : nil)
                }
                .onChange(of: scenePhase) { _, phase in
                    // 首次从 iPhone 开始训练后抬起手腕才打开 App 时，在前台补启动实时心率采集
                    if phase == .active {
                        health.setLiveWorkout(active: data.hasFullAccess ? data.active : nil)
                    }
                }
        }
    }
}
