import SwiftUI

/// 苹果果冻按压反馈：只缩放按钮本身，不移动任何外层界面。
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
                    .fill(tint.opacity(configuration.isPressed ? 0.95 : 0.82))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.18), lineWidth: 1)
                    )
                    .shadow(color: tint.opacity(0.35), radius: configuration.isPressed ? 4 : 12, y: 4)
            )
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .brightness(configuration.isPressed ? 0.10 : 0)
            .animation(.spring(response: 0.26, dampingFraction: 0.42, blendDuration: 0.15),
                       value: configuration.isPressed)
    }
}
