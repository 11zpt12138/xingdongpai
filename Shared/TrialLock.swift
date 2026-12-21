import SwiftUI

/// 试用到期后的只读模式文案与通用提示组件。
enum TrialLock {
    /// 所有受限入口统一提示语
    static let message = "试用已结束，解锁后继续训练"
    static let detail = "解锁专业版（¥2 买断永久）后即可开始新训练并记录；已有历史记录、动作库、统计与年度日历都会完整保留。"
}

/// 只读模式提示条：说明当前仍可查看哪些内容
struct TrialLockNotice: View {
    var compact: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.system(size: compact ? 11 : 13, weight: .bold))
                .foregroundColor(.xdAmber)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(TrialLock.message)
                    .font(.system(size: compact ? 11 : 13, weight: .heavy, design: .rounded))
                    .foregroundColor(.xdText)
                if !compact {
                    Text("历史训练记录、动作库、往期统计与年度日历仍可查看；¥2 买断后即可继续训练。")
                        .font(.caption2)
                        .foregroundColor(.xdSub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(compact ? 8 : 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: compact ? 12 : 16).fill(Color.xdAmber.opacity(0.10)))
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 12 : 16)
                .stroke(Color.xdAmber.opacity(0.35), lineWidth: 1)
        )
    }
}

extension View {
    /// 只读模式下把按钮置灰（降低不透明度与饱和度，保留可点按以弹出提示）
    func trialLockDimmed(_ locked: Bool) -> some View {
        self
            .opacity(locked ? 0.5 : 1)
            .saturation(locked ? 0.15 : 1)
    }
}

/// 受限操作统一弹窗：标题固定为「试用已结束，解锁后继续训练」
struct TrialLockAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    var detail: String
    var onUnlock: (() -> Void)?

    func body(content: Content) -> some View {
        content.alert(TrialLock.message, isPresented: $isPresented) {
            if let onUnlock {
                Button("去解锁") { onUnlock() }
            }
            Button("知道了", role: .cancel) {}
        } message: {
            Text(detail)
        }
    }
}

extension View {
    /// - Parameters:
    ///   - isPresented: 是否显示弹窗
    ///   - detail: 弹窗说明（手表端传入「请在 iPhone 解锁」等）
    ///   - onUnlock: 点「去解锁」时执行；为 nil 时只显示「知道了」
    func trialLockAlert(_ isPresented: Binding<Bool>,
                        detail: String = TrialLock.detail,
                        onUnlock: (() -> Void)? = nil) -> some View {
        modifier(TrialLockAlertModifier(isPresented: isPresented, detail: detail, onUnlock: onUnlock))
    }
}
