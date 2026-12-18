import SwiftUI

struct WatchContentView: View {
    var body: some View {
        TabView {
            WatchTrainingView()
                .tabItem { Label("训练", systemImage: "dumbbell.fill") }
            WatchBreathView()
                .tabItem { Label("呼吸", systemImage: "wind") }
            WatchProfileView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
        }
        .tint(.xdRed)
    }
}
