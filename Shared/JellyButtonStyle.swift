import SwiftUI

/// 苹果果冻按压反馈：按下微缩到 0.96 + 轻微内阴影，松手弹性回弹，不移动外层界面。
/// 只改手感三件事：缩放 / 内阴影 / 回弹曲线（去掉了以前按压时提亮底色的 brightness）。
struct JellyButtonStyle: ButtonStyle {
    var tint: Color = .xdRed

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .foregroundColor(.xdText)
            .font(.system(.headline, design: .rounded).weight(.semibold))
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        tint.opacity(pressed ? 0.95 : 0.82)
                            .shadow(.inner(color: .black.opacity(pressed ? 0.45 : 0),
                                           radius: 3, x: 0, y: 1))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.white.opacity(pressed ? 0.10 : 0))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(pressed ? Color.white.opacity(0.55) : Color.white.opacity(0.18),
                                    lineWidth: pressed ? 1.6 : 1)
                    )
                    .shadow(color: tint.opacity(pressed ? 0.45 : 0.30),
                            radius: pressed ? 5 : 12, y: 3)
            )
            .scaleEffect(pressed ? 0.96 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: pressed)
            .onChange(of: pressed) { _, isPressed in
                if isPressed { Haptics.tap() }
            }
    }
}

/// 用于文字按钮 / 图标按钮 / 列表行：同样给出缩放 + 按压高亮 + 轻触觉反馈。
struct PressablePlainStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.55 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}
