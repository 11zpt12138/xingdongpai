import SwiftUI

/// 第二批微交互共用：动效曲线与 reduce motion 兜底（系统开启「减弱动态效果」时一律降级为淡入/静态）。
enum XDMotion {
    /// 常规弹簧 ↔ 减少动态时改为短淡入曲线
    static func spring(_ reduce: Bool, response: Double, damping: Double) -> Animation {
        reduce ? .easeInOut(duration: 0.2) : .spring(response: response, dampingFraction: damping)
    }

    /// 橡皮筋阻尼：拖过边界后位移逐渐衰减，松手回弹
    static func rubberBand(_ overshoot: CGFloat, limit: CGFloat) -> CGFloat {
        guard overshoot > 0, limit > 0 else { return 0 }
        return limit * (1 - 1 / (overshoot * 0.55 / limit + 1))
    }
}

extension View {
    /// 仅在非 reduce motion 时套 matchedGeometryEffect；reduce motion 下直接呈现（配合淡入）
    @ViewBuilder
    func matchedIf(_ enabled: Bool, id: String, in namespace: Namespace.ID, isSource: Bool = true) -> some View {
        if enabled {
            self.matchedGeometryEffect(id: id, in: namespace, isSource: isSource)
        } else {
            self
        }
    }
}

// MARK: - 首页入场只播一次

/// 首页（训练 tab）的弹簧交错入场只在本次启动第一次出现时播一次；
/// 从详情页 / 训练面板 / 其它 tab 返回首页时直接到位，避免“东西弹一下冒出来”的重影感。
enum XDHomeEntrance {
    static var played = false
}

// MARK: - ① 3D 倾斜光影：按压随触点俯仰（最大 6°）+ 白色 4%→8% 镜面高光跟手，松手阻尼回正

struct Tilt3DHighlightModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
    var maxAngle: Double = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressed = false
    @State private var touch: CGPoint = .zero
    @State private var size: CGSize = .zero

    private var nx: CGFloat {
        guard size.width > 0 else { return 0 }
        return min(max(touch.x / size.width - 0.5, -0.5), 0.5)
    }

    private var ny: CGFloat {
        guard size.height > 0 else { return 0 }
        return min(max(touch.y / size.height - 0.5, -0.5), 0.5)
    }

    /// 触点靠上 → 顶部向后仰；靠右 → 右侧向后转，最大 6°
    private var pitch: Double { Double(-ny) * maxAngle * 2 }
    private var yaw: Double { Double(nx) * maxAngle * 2 }

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { size = proxy.size }
                        .onChange(of: proxy.size) { _, newSize in size = newSize }
                }
            )
            .overlay {
                GeometryReader { proxy in
                    let cx = size.width > 0 ? min(max(touch.x, 0), proxy.size.width) / max(proxy.size.width, 1) : 0.5
                    let cy = size.height > 0 ? min(max(touch.y, 0), proxy.size.height) / max(proxy.size.height, 1) : 0.5
                    RadialGradient(
                        gradient: Gradient(stops: [
                            .init(color: Color.white.opacity(pressed ? 0.08 : 0), location: 0),
                            .init(color: Color.white.opacity(pressed ? 0.04 : 0), location: 0.55),
                            .init(color: .clear, location: 1)
                        ]),
                        center: UnitPoint(x: cx, y: cy),
                        startRadius: 0,
                        endRadius: max(proxy.size.width, proxy.size.height) * 0.9
                    )
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .allowsHitTesting(false)
                .animation(.easeOut(duration: 0.16), value: pressed)
            }
            .rotation3DEffect(.degrees(reduceMotion ? 0 : (pressed ? pitch : 0)),
                              axis: (x: 1, y: 0, z: 0), perspective: 0.55)
            .rotation3DEffect(.degrees(reduceMotion ? 0 : (pressed ? yaw : 0)),
                              axis: (x: 0, y: 1, z: 0), perspective: 0.55)
            .animation(XDMotion.spring(reduceMotion, response: 0.32, damping: 0.72), value: pressed)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        let distance = hypot(value.translation.width, value.translation.height)
                        if !pressed {
                            // 手指移动超过 10pt 视为滚动 / 拖动，不进入按压倾斜
                            if distance < 10 {
                                touch = value.location
                                pressed = true
                            }
                        } else if distance > 16 {
                            pressed = false
                        } else {
                            touch = value.location
                        }
                    }
                    .onEnded { _ in
                        pressed = false
                    }
            )
    }
}

extension View {
    func tilt3DHighlight(cornerRadius: CGFloat = 24) -> some View {
        modifier(Tilt3DHighlightModifier(cornerRadius: cornerRadius))
    }
}

// MARK: - ⑥ 弥散光晕边框：缓慢旋转的绿色渐变描边 + 呼吸光晕（仅两个状态出现，平时不渲染）

struct AuraGlowBorderModifier: ViewModifier {
    var isActive: Bool
    var cornerRadius: CGFloat = 18

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spin = false
    @State private var breathe = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if isActive {
                    ZStack {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(Color.xdGreen.opacity(0.50), lineWidth: 9)
                            .blur(radius: 11)
                            .opacity(reduceMotion ? 0.55 : (breathe ? 0.90 : 0.38))
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(
                                AngularGradient(
                                    gradient: Gradient(colors: [
                                        Color.xdGreen.opacity(0.0),
                                        Color.xdGreen.opacity(0.88),
                                        Color.xdGreen.opacity(0.24),
                                        Color.xdGreen.opacity(0.0)
                                    ]),
                                    center: .center
                                ),
                                lineWidth: 2
                            )
                            .rotationEffect(.degrees(reduceMotion ? 0 : (spin ? 360 : 0)))
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: isActive)
            .onAppear { syncAnimation() }
            .onChange(of: isActive) { _, _ in syncAnimation() }
            .onChange(of: reduceMotion) { _, _ in syncAnimation() }
    }

    private func syncAnimation() {
        guard isActive, !reduceMotion else {
            spin = false
            breathe = false
            return
        }
        withAnimation(.linear(duration: 5.5).repeatForever(autoreverses: false)) { spin = true }
        withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { breathe = true }
    }
}

extension View {
    func auraGlowBorder(isActive: Bool, cornerRadius: CGFloat = 18) -> some View {
        modifier(AuraGlowBorderModifier(isActive: isActive, cornerRadius: cornerRadius))
    }
}
