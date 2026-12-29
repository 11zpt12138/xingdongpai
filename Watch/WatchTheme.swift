import SwiftUI

/// Apple Watch 配色：iPhone 端品牌红体系（主强调 xdRed #FD433A / 高光 xdRedLite #FF7A6E）
/// 正红只用在关键按钮、当前状态、计时；背景近黑，卡片中性深色，暗红作底。
enum WatchTheme {
    static let accent = Color.xdRed              // #FD433A 主强调
    static let accentHi = Color.xdRedLite        // #FF7A6E 高光
    static let accentDeep = Color(hex: 0x3A1213) // 暗红底
    static let accentDeeper = Color(hex: 0x4A1614)
    static let bg = Color(hex: 0x08070D)         // 近黑背景
    static let card = Color(hex: 0x141120)       // 中性深色卡片
    static let cardHi = Color(hex: 0x1B182D)     // 高一级卡片 / 按钮底
    static let tile = Color(hex: 0x1B182D)
    static let red = Color(hex: 0xFF453A)
    static let redDeep = Color(hex: 0x4A1614)
    static let yellow = Color(hex: 0xFFD43B)
    static let yellowDeep = Color(hex: 0x3E3410)
    static let sub = Color.white.opacity(0.62)
    static let hairline = Color.white.opacity(0.10)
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

/// 手表重量 / 次数草稿的持久化键：切页重建视图时保留用户调好的重量与次数
enum WatchSetDraftKey {
    static let weight = "watch.setDraft.weight"
    static let reps = "watch.setDraft.reps"
    static let step = "watch.setDraft.weightStep"
    static let exerciseID = "watch.setDraft.exerciseID"
}

/// 只读模式统一提示（手表端固定引导去 iPhone 解锁）
enum WatchLock {
    static let detail = "请在 iPhone 的「我的」里解锁专业版（¥2 买断永久），解锁后即可继续训练并记录。"
}

/// 首页 / 呼吸：近黑到暗红的径向渐变（仅使用主题 token）
struct WatchRadialBackground: View {
    var body: some View {
        ZStack {
            WatchTheme.bg.ignoresSafeArea()
            RadialGradient(colors: [WatchTheme.accentDeep.opacity(0.85),
                                    WatchTheme.accentDeep.opacity(0.35),
                                    WatchTheme.bg],
                           center: UnitPoint(x: 0.5, y: 0.46),
                           startRadius: 10, endRadius: 250)
        }
        .ignoresSafeArea()
    }
}

/// 控制页 / 详情 / 概览：近黑底 + 极淡暗红光晕（仅使用主题 token）
struct WatchDarkBackground: View {
    var body: some View {
        ZStack {
            WatchTheme.bg.ignoresSafeArea()
            RadialGradient(colors: [WatchTheme.accentDeep.opacity(0.48),
                                    WatchTheme.bg,
                                    WatchTheme.bg],
                           center: UnitPoint(x: 0.5, y: 0.32),
                           startRadius: 8, endRadius: 260)
        }
        .ignoresSafeArea()
    }
}

/// 毛玻璃圆形按钮（点击目标 ≥ 44pt）
struct WatchGlassCircleButton: View {
    let icon: String
    var size: CGFloat = 44
    var tint: Color = .white
    var active: Bool = false
    var accessibility: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(.ultraThinMaterial)
                Circle().fill(active ? WatchTheme.accent.opacity(0.22) : WatchTheme.card.opacity(0.55))
                Circle().fill(active ? Color.clear : Color.white.opacity(0.04))
                Image(systemName: icon)
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundColor(active ? WatchTheme.accentHi : tint)
            }
            .frame(width: max(44, size), height: max(44, size))
            .overlay(
                Circle().stroke(active ? WatchTheme.accent.opacity(0.65) : WatchTheme.hairline, lineWidth: 1)
            )
            .contentShape(Circle())
        }
        .buttonStyle(PressablePlainStyle())
        .accessibilityLabel(accessibility ?? icon)
    }
}

/// 深色毛玻璃圆角卡片（中性深色底 + 极细描边）
struct WatchGlassCardModifier: ViewModifier {
    var radius: CGFloat = 20
    var tint: Color = Color.white.opacity(0.03)

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(WatchTheme.card.opacity(0.78))
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(tint)
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(WatchTheme.hairline, lineWidth: 1)
            )
    }
}

extension View {
    func watchGlassCard(radius: CGFloat = 20, tint: Color = Color.white.opacity(0.03)) -> some View {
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

/// 主操作按钮（品牌红底白字，仅用于关键按钮）
struct WatchPrimaryButtonStyle: ButtonStyle {
    var fill: Color = WatchTheme.accent
    var fg: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(fg)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(fill.opacity(configuration.isPressed ? 0.76 : 0.96))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

/// 次操作按钮（中性深色底）
struct WatchSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.white)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(WatchTheme.cardHi.opacity(configuration.isPressed ? 0.95 : 0.78))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(configuration.isPressed ? Color.white.opacity(0.22) : WatchTheme.hairline, lineWidth: 1)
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
                    .foregroundColor(.white.opacity(0.5))
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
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
