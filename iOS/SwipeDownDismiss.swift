import SwiftUI
import UIKit

/// 下拉退出：任意详情页 / 面板 / 训练页，从上往下拖过阈值就退出这一层（不依赖系统 sheet 手势）。
/// 只在「手指起点在上半屏」时生效，避免和页面内容向上滑动（往上翻）打架；拖动过程整页跟手位移，
/// 松手未过阈值则阻尼回弹。
struct SwipeDownDismissModifier: ViewModifier {
    /// 触发退出的拖动距离（pt）
    var threshold: CGFloat = 130
    /// 允许起手的位置占屏高比例（0~1），0.62 表示屏幕上方 62% 起手才认
    var armRegion: CGFloat = 0.62
    var enabled: Bool = true
    /// 自定义退出动作（原地展开的面板没有 presentation，需要回调而不是 dismiss）
    var onDismiss: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @State private var offset: CGFloat = 0
    @State private var armed = false

    func body(content: Content) -> some View {
        GeometryReader { proxy in
            content
                .offset(y: offset)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8, coordinateSpace: .local)
                        .onChanged { value in
                            guard enabled else { return }
                            let dy = value.translation.height
                            let dx = value.translation.width
                            // 竖向拖动且向下，才进入下拉手感
                            guard dy > 0, dy > abs(dx) * 1.15 else {
                                if armed { armed = false; offset = 0 }
                                return
                            }
                            if !armed {
                                // 起手位置太靠下（正在翻内容）就不接管
                                guard value.startLocation.y < proxy.size.height * armRegion else { return }
                                armed = true
                            }
                            offset = XDMotion.rubberBand(dy, limit: 420)
                        }
                        .onEnded { value in
                            guard armed else { return }
                            armed = false
                            let passed = value.translation.height > threshold
                                || value.predictedEndTranslation.height > threshold * 2.1
                            if passed {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                withAnimation(reduceMotion ? .linear(duration: 0.12) : .easeIn(duration: 0.18)) {
                                    offset = proxy.size.height
                                }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                                    offset = 0
                                    if let onDismiss { onDismiss() } else { dismiss() }
                                }
                            } else {
                                withAnimation(XDMotion.spring(reduceMotion, response: 0.34, damping: 0.86)) {
                                    offset = 0
                                }
                            }
                        }
                )
                // 顶部一条 4pt 宽的“抓手”提示（不影响布局，纯视觉引导）
                .overlay(alignment: .top) {
                    if enabled {
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                            .frame(width: 44, height: 4)
                            .padding(.top, 8)
                            .opacity(offset > 6 ? 0 : 1)
                            .animation(.easeOut(duration: 0.15), value: offset > 6)
                            .allowsHitTesting(false)
                    }
                }
        }
    }
}

extension View {
    /// 加一层「下拉即退出」的手势；`enabled: false` 时完全不接管（给需要保留滚动的页面临时关掉）
    /// `on` 不为空时用它代替系统 dismiss（原地展开的面板 / 详情层用这个回调关自己）
    func swipeDownToDismiss(enabled: Bool = true, threshold: CGFloat = 130, on: (() -> Void)? = nil) -> some View {
        modifier(SwipeDownDismissModifier(threshold: threshold, enabled: enabled, onDismiss: on))
    }
}

/// 返回上一层时用的“无动画”事务：把入场 / 回弹动画全部关掉，避免退回主界面时整页弹一下。
extension Transaction {
    static var noAnimation: Transaction {
        var t = Transaction()
        t.disablesAnimations = true
        return t
    }
}
