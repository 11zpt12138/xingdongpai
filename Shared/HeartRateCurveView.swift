import SwiftUI

/// 心率曲线 + 磁吸游标。
/// 手指在曲线上拖动时，游标吸附到最近的真实采样点（不插值、不造点），气泡显示该点的 bpm 与时间；
/// 松手 1.5 秒后游标回到实时位置（最新采样点）。
struct HeartRateCurveView: View {
    /// 时间正序的心率采样（最近约 3 分钟）
    let samples: [(date: Date, bpm: Int)]
    var tint: Color = .xdAccent
    var chartHeight: CGFloat = 78
    /// 悬浮气泡里时间前缀（实时位置显示「实时」，拖动时显示具体时间）
    var showsLiveBadge: Bool = true

    @State private var selectedIndex: Int?
    @State private var glow = false
    @State private var settleWork: DispatchWorkItem?

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    private var lo: Int { max(35, (samples.map { $0.bpm }.min() ?? 60) - 8) }
    private var hi: Int { min(230, (samples.map { $0.bpm }.max() ?? 120) + 8) }

    var body: some View {
        Group {
            if samples.count < 2 {
                Text("心率曲线：训练中读到实时心率后显示（最近 3 分钟）")
                    .font(.caption2)
                    .foregroundColor(.xdSub)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: chartHeight)
            } else {
                GeometryReader { geo in
                    let size = geo.size
                    let active = selectedIndex ?? (samples.count - 1)
                    let pt = point(active, size: size)
                    ZStack(alignment: .topLeading) {
                        // 背景参考线
                        Path { p in
                            p.move(to: CGPoint(x: 0, y: size.height))
                            p.addLine(to: CGPoint(x: size.width, y: size.height))
                        }
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)

                        // 面积淡填充
                        areaPath(size: size)
                            .fill(LinearGradient(colors: [tint.opacity(0.20), tint.opacity(0.01)],
                                                 startPoint: .top, endPoint: .bottom))

                        // 折线
                        linePath(size: size)
                            .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                        // 磁吸游标：竖线 + 圆点光晕
                        if selectedIndex != nil {
                            Path { p in
                                p.move(to: CGPoint(x: pt.x, y: 0))
                                p.addLine(to: CGPoint(x: pt.x, y: size.height))
                            }
                            .stroke(Color.white.opacity(0.28), lineWidth: 1)
                        }

                        Circle()
                            .fill(tint.opacity(0.18))
                            .frame(width: 18, height: 18)
                            .scaleEffect(glow ? 1.4 : 1.0)
                            .position(x: pt.x, y: pt.y)

                        Circle()
                            .fill(tint)
                            .frame(width: 8, height: 8)
                            .overlay(Circle().stroke(Color.xdBg, lineWidth: 1.5))
                            .position(x: pt.x, y: pt.y)

                        // 气泡：bpm + 时间（贴边时自动收进画布内）
                        bubble(active: active)
                            .position(x: min(max(pt.x, 62), max(size.width - 62, 62)),
                                      y: max(16, pt.y - 26))
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard samples.count > 1 else { return }
                                settleWork?.cancel()
                                let x = min(max(value.location.x, 0), size.width)
                                let idx = nearestIndex(toX: x, width: size.width)
                                if selectedIndex != idx {
                                    selectedIndex = idx
                                    if idx != samples.count - 1 { Haptics.tap() }
                                }
                                if !glow { glow = true }
                            }
                            .onEnded { _ in scheduleReset() }
                    )
                }
                .frame(height: chartHeight)
                .animation(.easeInOut(duration: 0.16), value: selectedIndex)
                .animation(glow ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true)
                                : .easeOut(duration: 0.2), value: glow)
            }
        }
    }

    // MARK: - 绘制

    private func point(_ index: Int, size: CGSize) -> CGPoint {
        let n = samples.count
        let x = n <= 1 ? size.width : size.width * CGFloat(index) / CGFloat(n - 1)
        let span = Double(max(1, hi - lo))
        let t = (Double(samples[index].bpm) - Double(lo)) / span
        let y = size.height * (1 - CGFloat(min(max(t, 0), 1)))
        return CGPoint(x: x, y: min(max(y, 2), size.height - 2))
    }

    private func linePath(size: CGSize) -> Path {
        var p = Path()
        for i in 0..<samples.count {
            let pt = point(i, size: size)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }

    private func areaPath(size: CGSize) -> Path {
        var p = linePath(size: size)
        let last = point(samples.count - 1, size: size)
        let first = point(0, size: size)
        p.addLine(to: CGPoint(x: last.x, y: size.height))
        p.addLine(to: CGPoint(x: first.x, y: size.height))
        p.closeSubpath()
        return p
    }

    @ViewBuilder
    private func bubble(active: Int) -> some View {
        let s = samples[active]
        let live = selectedIndex == nil
        let timeText = live ? "实时" : Self.timeFormatter.string(from: s.date)
        HStack(spacing: 4) {
            Text("\(s.bpm)")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(s.bpm)))
                .foregroundColor(.xdText)
            Text("bpm")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.xdSub)
            Text(timeText)
                .font(.system(size: 9, weight: .semibold))
                .monospacedDigit()
                .foregroundColor(live ? .xdAccent : .xdSub)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.xdCard2))
        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
        .animation(.snappy(duration: 0.25), value: s.bpm)
    }

    // MARK: - 磁吸与回位

    private func nearestIndex(toX x: CGFloat, width: CGFloat) -> Int {
        let n = samples.count
        guard n > 1, width > 0 else { return max(0, n - 1) }
        let step = width / CGFloat(n - 1)
        let idx = Int((x / step).rounded())
        return min(max(idx, 0), n - 1)
    }

    private func scheduleReset() {
        settleWork?.cancel()
        let work = DispatchWorkItem {
            withAnimation(.easeOut(duration: 0.25)) {
                selectedIndex = nil
                glow = false
            }
        }
        settleWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }
}
