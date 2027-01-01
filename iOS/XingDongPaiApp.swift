import SwiftUI

@main
struct XingDongPaiApp: App {
    @StateObject private var data = DataStore()
    @StateObject private var health = HealthKitManager()
    @StateObject private var purchase = PurchaseManager()
    @StateObject private var sync = WatchSync.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-shot"), i + 1 < args.count {
            UserDefaults.standard.set(args[i + 1], forKey: "xd.shot")
        } else {
            UserDefaults.standard.removeObject(forKey: "xd.shot")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(data)
                .environmentObject(health)
                .environmentObject(purchase)
                .environmentObject(sync)
                .preferredColorScheme(.dark)
                .onAppear {
                    sync.bind(data)
                    sync.bindHealth(health)
                    health.configure(profile: data.profile)
                    health.updateActive(data.active)
                    health.authorize()
                    #if targetEnvironment(simulator)
                    health.startSimulatedHeartRateIfNeeded()
                    #endif
                    WorkoutLiveActivityManager.shared.sync(active: data.active, heartRate: health.heartRate)
                    Task { await purchase.load() }
                }
                .onChange(of: data.active) { _, session in
                    health.updateActive(session)
                    WorkoutLiveActivityManager.shared.sync(active: session, heartRate: health.heartRate)
                }
                .onChange(of: health.heartRate) { _, hr in
                    guard data.active != nil else { return }
                    WorkoutLiveActivityManager.shared.sync(active: data.active, heartRate: hr)
                }
                .onChange(of: purchase.isPro) { newValue in
                    data.setPro(newValue)
                }
                .onChange(of: data.profile) { _, newProfile in
                    health.configure(profile: newProfile)
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        data.refreshTrial()
                        Task { await purchase.refresh() }
                    }
                }
        }
    }
}
