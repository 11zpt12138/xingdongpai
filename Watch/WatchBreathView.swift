import SwiftUI

struct WatchBreathView: View {
    @State private var mode: BreathMode = .strength
    @State private var show = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    Picker("模式", selection: $mode) {
                        ForEach(BreathMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    Text("吸气时手表会震动一次")
                        .font(.caption2).foregroundColor(.xdSub)
                        .multilineTextAlignment(.center)

                    Button { show = true } label: {
                        HStack { Image(systemName: "wind"); Text("开始呼吸") }
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdIndigo))
                }
                .padding(.vertical, 4)
            }
            .navigationTitle("呼吸")
            .sheet(isPresented: $show) {
                BreathSheetView(mode: mode, hapticsEnabled: true)
            }
        }
    }
}
