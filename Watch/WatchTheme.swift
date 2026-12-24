import SwiftUI

/// Apple Watch 配色：与 iPhone 共用 XDLevel 亮度阶梯（L0 / L1 / L2 / L4，屏幕小少一层 L3）。
/// 亮度值完全一致，只靠亮度差区分层级；酒红强调沿用 Shared/Theme 的 xdWine 系，仅用于关键状态。
enum WatchTheme {
    static let accent = Color.xdWine              // #8B1E2D 酒红主强调
    static let accentHi = Color.xdWineHi          // #C9404F 高光酒红（暗底文字/图标）
    static let accentDeep = Color.xdWineDeep      // #3A0E16 暗红酒底
    static let accentDeeper = Color.xdWineDeeper  // #4A121C 深一档暗红
    static let bg = XDLevel.l0                    // 页面背景（最深）
    static let card = XDLevel.l1                  // 卡片底色
    static let cardHi = XDLevel.l2                // 卡片高亮 / 选中态
    static let tile = XDLevel.l2                  // 控件底
    static let red = Color.xdWineRed              // #C0384B 结束/危险操作
    static let redDeep = Color.xdWineDeeper       // #4A121C 暗红底
    static let yellow = Color(hex: 0xFFD43B)
    static let yellowDeep = Color(hex: 0x3E3410)
    static let sub = XDLevel.secondaryText
}

/// 手表分页索引：控制页在首页左侧（首页往右滑进入控制页），默认显示首页
/// 0 训练控制 → 1 首页（默认）→ 2 信息概览 → 3 可调速页 → 4 动作详情 → 5 呼吸 → 6 我的
enum WatchPage {
    static let control = 0
    static let home = 1
    static let overview = 2
    static let weight = 3
    static let detail = 4
    static let breath = 5
    static let profile = 6
}

/// 只读模式统一提示（手表端固定引导去 iPhone 解锁）
enum WatchLock {
    static let detail = "请在 iPhone 的「我的」里解锁专业版（¥2 买断永久），解锁后即可继续训练并记录。"
}

/// 首页 / 呼吸：统一 L0 背景（不额外染暖或染冷）
struct WatchRadialBackground: View {
    var body: some View {
        XDLevel.l0.ignoresSafeArea()
    }
}

/// 控制页 / 详情 / 概览：统一 L0 背景
struct WatchDarkBackground: View {
    var body: some View {
        XDLevel.l0.ignoresSafeArea()
    }
}

/// 圆形按钮（点击目标 ≥ 44pt；层级靠 L2 与 L0 的亮度差）
struct WatchGlassCircleButton: View {
    let icon: String
    var size: CGFloat = 44
    var tint: Color = XDLevel.l4
    var active: Bool = false
    var accessibility: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(active ? WatchTheme.accent : XDLevel.l2)
                Image(systemName: icon)
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundColor(active ? XDLevel.l4 : tint)
            }
            .frame(width: max(44, size), height: max(44, size))
            .contentShape(Circle())
        }
        .buttonStyle(PressablePlainStyle())
        .accessibilityLabel(accessibility ?? icon)
    }
}

/// 深色圆角卡片（L1 底，高亮态通过 tint 传 L2；手表端不用描边区分层级）
struct WatchGlassCardModifier: ViewModifier {
    var radius: CGFloat = 20
    var tint: Color = Color.clear

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(XDLevel.l1)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(tint)
                }
            )
    }
}

extension View {
    func watchGlassCard(radius: CGFloat = 20, tint: Color = Color.clear) -> some View {
        modifier(WatchGlassCardModifier(radius: radius, tint: tint))
    }
}

/// 大按钮 / 卡片按压缩放
struct WatchTileButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.93

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .brightness(configuration.isPressed ? 0.07 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

/// 主操作按钮（酒红底 L4 字，仅用于关键按钮）
struct WatchPrimaryButtonStyle: ButtonStyle {
    var fill: Color = WatchTheme.accent
    var fg: Color = XDLevel.l4

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(fg)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(fill.opacity(configuration.isPressed ? 0.76 : 0.96))
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

/// 次操作按钮（L2 中性深色底 + L4 字）
struct WatchSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(XDLevel.l4)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(XDLevel.l2)
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

/// 只读模式功能占位页（呼吸等专业功能）
struct WatchLockedPage: View {
    let title: String
    let icon: String

    var body: some View {
        ZStack {
            WatchDarkBackground().ignoresSafeArea()
            VStack(spacing: 7) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(WatchTheme.yellow)
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(WatchTheme.sub)
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(XDLevel.l4)
                Text(TrialLock.message)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(WatchTheme.accentHi)
                    .multilineTextAlignment(.center)
                Text("请去 iPhone 解锁专业版（¥2 买断永久）")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(WatchTheme.sub)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 12)
        }
    }
}

/// 手表端共用业务解析：当前动作、项目名/图标、下一动作、默认重量次数
enum WatchWorkout {
    static let pickKey = "watch.currentExerciseID"

    static func currentExercise(data: DataStore, pickedID: String) -> Exercise {
        if let a = data.active, a.mode == "strength",
           let id = a.exerciseID, let ex = ExerciseLibrary.byID(id) {
            return ex
        }
        if !pickedID.isEmpty, let ex = ExerciseLibrary.byID(pickedID) {
            return ex
        }
        if let first = data.todayPlan.items.first, let ex = ExerciseLibrary.byID(first.exerciseID) {
            return ex
        }
        return ExerciseLibrary.all[0]
    }

    static func projectTitle(data: DataStore, exercise: Exercise) -> String {
        if let a = data.active {
            if a.mode == "cardio" { return "\(a.cardioKind ?? "有氧")训练" }
            return "功能性力量训练"
        }
        if exercise.category == "有氧" { return exercise.name }
        return "功能性力量训练"
    }

    static func projectIcon(data: DataStore, exercise: Exercise) -> String {
        if let a = data.active, a.mode == "cardio" {
            return cardioIcon(a.cardioKind ?? "跑步")
        }
        return icon(for: exercise)
    }

    /// 首页大图标功能色：力量 / 有氧（与手机端同一套图标亮度）
    static func projectTone(data: DataStore, exercise: Exercise) -> Color {
        if let a = data.active, a.mode == "cardio" { return XDIcon.cardioKind(a.cardioKind ?? "跑步") }
        if exercise.category == "有氧" { return XDIcon.cardioKind(exercise.name) }
        return XDIcon.strength
    }

    static func icon(for ex: Exercise) -> String {
        if ex.category == "有氧" { return cardioIcon(ex.name) }
        return "figure.strengthtraining.functional"
    }

    static func cardioIcon(_ kind: String) -> String {
        switch kind {
        case "跑步": return "figure.run"
        case "爬坡走": return "figure.hiking"
        case "单车": return "figure.outdoor.cycle"
        case "划船机": return "figure.rower"
        default: return "figure.mixed.cardio"
        }
    }

    static func nextExercise(data: DataStore, after ex: Exercise) -> Exercise? {
        let ids = data.todayPlan.items.map { $0.exerciseID }
        guard !ids.isEmpty else { return nil }
        if let i = ids.firstIndex(of: ex.id) {
            guard i + 1 < ids.count else { return nil }
            return ExerciseLibrary.byID(ids[i + 1])
        }
        return ids.first(where: { $0 != ex.id }).flatMap { ExerciseLibrary.byID($0) }
    }

    static func defaultSet(data: DataStore, exercise: Exercise) -> (weight: Double, reps: Int) {
        if let last = data.sets.last(where: { $0.exerciseID == exercise.id }) {
            return (last.weight, last.reps)
        }
        let plan = data.todayPlan.items.first(where: { $0.exerciseID == exercise.id })
        let reps = min(max(plan?.reps ?? 10, 1), 50)
        return (20, reps)
    }

    static func lastSetText(data: DataStore, exercise: Exercise) -> String {
        if let last = data.sets.last(where: { $0.exerciseID == exercise.id }) {
            return "上次 \(Formatters.weight(last.weight)) kg × \(last.reps)"
        }
        return "暂无历史"
    }
}
