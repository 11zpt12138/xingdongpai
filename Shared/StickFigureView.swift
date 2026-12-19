import SwiftUI

/// 侧视火柴人 + 侧视器械。用于运动时提醒姿势。
struct StickFigureView: View {
    let equipment: String
    let phase: Int

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let swing: CGFloat = (phase % 2 == 0) ? -h * 0.05 : h * 0.05

            ZStack {
                EquipmentShape(kind: equipment)
                    .stroke(Color.xdRed.opacity(0.55), style: StrokeStyle(lineWidth: max(2, w * 0.012), lineCap: .round, lineJoin: .round))

                Path { p in
                    // 头
                    p.addEllipse(in: CGRect(x: w * 0.46, y: h * 0.10, width: w * 0.10, height: h * 0.10))
                    // 躯干
                    p.move(to: CGPoint(x: w * 0.51, y: h * 0.21))
                    p.addLine(to: CGPoint(x: w * 0.48, y: h * 0.52))
                    // 手臂（侧视前后摆动）
                    p.move(to: CGPoint(x: w * 0.51, y: h * 0.26))
                    p.addLine(to: CGPoint(x: w * 0.62, y: h * 0.34 + swing))
                    p.addLine(to: CGPoint(x: w * 0.70, y: h * 0.27 + swing))
                    // 腿
                    p.move(to: CGPoint(x: w * 0.48, y: h * 0.52))
                    p.addLine(to: CGPoint(x: w * 0.39, y: h * 0.70))
                    p.addLine(to: CGPoint(x: w * 0.45, y: h * 0.88))
                    p.move(to: CGPoint(x: w * 0.48, y: h * 0.52))
                    p.addLine(to: CGPoint(x: w * 0.58, y: h * 0.72 - swing * 0.5))
                    p.addLine(to: CGPoint(x: w * 0.67, y: h * 0.88))
                }
                .stroke(Color.xdText, style: StrokeStyle(lineWidth: max(2.5, w * 0.016), lineCap: .round, lineJoin: .round))

                Circle()
                    .fill(Color.xdRed)
                    .frame(width: max(4, w * 0.022))
                    .position(x: w * 0.70, y: h * 0.27 + swing)
            }
        }
    }
}

struct EquipmentShape: Shape {
    let kind: String

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: w * x, y: h * y) }
        func roundRect(_ x: CGFloat, _ y: CGFloat, _ rw: CGFloat, _ rh: CGFloat) {
            p.addRoundedRect(in: CGRect(x: w * x, y: h * y, width: w * rw, height: h * rh),
                             cornerSize: CGSize(width: w * 0.015, height: h * 0.015))
        }
        switch kind {
        case "杠铃":
            p.move(to: point(0.06, 0.34)); p.addLine(to: point(0.94, 0.34))
            roundRect(0.12, 0.28, 0.05, 0.12); roundRect(0.83, 0.28, 0.05, 0.12)
        case "卧推凳":
            roundRect(0.18, 0.55, 0.64, 0.07)
            p.move(to: point(0.28, 0.62)); p.addLine(to: point(0.25, 0.86))
            p.move(to: point(0.72, 0.62)); p.addLine(to: point(0.75, 0.86))
        case "绳索", "下拉器":
            p.move(to: point(0.72, 0.08)); p.addLine(to: point(0.72, 0.70))
            roundRect(0.68, 0.70, 0.08, 0.05)
        case "跑步机", "坡度跑步机":
            p.move(to: point(0.12, 0.82)); p.addLine(to: point(0.88, 0.72))
            roundRect(0.10, 0.82, 0.80, 0.05)
            p.move(to: point(0.80, 0.30)); p.addLine(to: point(0.80, 0.70))
        case "瑜伽垫":
            roundRect(0.10, 0.86, 0.80, 0.09)
        default:
            break
        }
        return p
    }
}

struct Formatters {
    static func kcal(_ value: Double) -> String { "\(Int(value.rounded())) kcal" }
    static func km(_ value: Double) -> String { String(format: "%.2f km", value) }
    static func minutes(_ seconds: TimeInterval) -> String { "\(Int(seconds / 60)) 分" }
    static func mmss(_ seconds: Int) -> String {
        let s = max(0, seconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
    /// 重量显示：整数不带小数（20kg / 22.5kg）
    static func weight(_ value: Double) -> String {
        value == value.rounded() ? String(format: "%.0f", value) : String(format: "%.1f", value)
    }
}
