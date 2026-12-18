import SwiftUI

@main
struct XingDongPaiWatchApp: App {
    @StateObject private var data = DataStore()
    @StateObject private var health = HealthKitManager()
    @StateObject private var sync = WatchSync.shared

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
                }
        }
    }
}
