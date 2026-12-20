import SwiftUI

struct WatchBreathView: View {
    @EnvironmentObject var data: DataStore
    @State private var mode: BreathMode = .strength
    @State private var show = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if data.hasFullAccess {
                    VStack(spacing: 10) {
                        // watchOS 没有 .segmented 样式，用胶囊按钮选模式
                        HStack(spacing: 4) {
                            ForEach(BreathMode.allCases) { m in
                                Button {
                                    mode = m
                                } label: {
                                    Text(m.rawValue)
                                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 28)
                                        .background(Capsule().fill(mode == m ? Color.xdBlue.opacity(0.30) : Color.white.opacity(0.06)))
                                        .overlay(Capsule().stroke(mode == m ? Color.xdBlue.opacity(0.55) : Color.white.opacity(0.08), lineWidth: 0.8))
                                        .foregroundColor(mode == m ? .xdBlueHi : .xdSub)
                                }
                                .buttonStyle(PressablePlainStyle())
                            }
                        }

                        Text(data.hapticOn ? "吸气时手表会轻震一次 · 开关在呼吸页里" : "震动已关闭 · 呼吸节拍照常")
                            .font(.caption2).foregroundColor(.xdSub)
                            .multilineTextAlignment(.center)

                        Button { show = true } label: {
                            HStack { Image(systemName: "wind"); Text("开始呼吸") }
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(JellyButtonStyle(tint: .xdBlue))
                    }
                    .padding(.vertical, 4)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "lock.fill")
                            .font(.title3)
                            .foregroundColor(.xdRedLite)
                        Text("专业版试用已结束")
                            .font(.headline)
                            .foregroundColor(.xdText)
                        Text("请在 iPhone 的「我的」里解锁专业版，¥2 买断永久使用。")
                            .font(.caption2)
                            .foregroundColor(.xdSub)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.vertical, 10)
                }
            }
            .navigationTitle("呼吸")
            .sheet(isPresented: $show) {
                BreathSheetView(mode: mode)
            }
        }
    }
}
