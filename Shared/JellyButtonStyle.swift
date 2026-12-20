import SwiftUI

/// 苹果果冻按压反馈：缩放按钮本身 + 明显的亮边/底色变化 + 轻触觉，不移动外层界面。
struct JellyButtonStyle: ButtonStyle {
    var tint: Color = .xdRed

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.xdText)
            .font(.system(.headline, design: .rounded).weight(.semibold))
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 1.0 : 0.82))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.white.opacity(configuration.isPressed ? 0.14 : 0))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(configuration.isPressed ? Color.white.opacity(0.60) : Color.white.opacity(0.18),
                                    lineWidth: configuration.isPressed ? 1.6 : 1)
                    )
                    .shadow(color: tint.opacity(configuration.isPressed ? 0.55 : 0.30),
                            radius: configuration.isPressed ? 5 : 12, y: 3)
            )
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .brightness(configuration.isPressed ? 0.16 : 0)
            .opacity(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.20, dampingFraction: 0.55, blendDuration: 0.10),
                       value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

/// 用于文字按钮 / 图标按钮 / 列表行：同样给出缩放 + 按压高亮 + 轻触觉反馈。
struct PressablePlainStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.55 : 1)
            .brightness(configuration.isPressed ? 0.10 : 0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}
