import SwiftUI

/// Apple Watch 配色：与手机端品牌一致
/// 品牌红 #FD433A 做唯一强调色，琥珀 #F5A524 只做状态色（暂停 / 未解锁）+ 一层余光，
/// 底色改成中性暖黑 #0B0909，不再用绿青那套环境光。
enum WatchTheme {
    static let accent = Color(hex: 0xFD433A)           // 品牌红，唯一强调色
    static let accentHi = Color(hex: 0xFF7A6E)         // 小字 / 图标用的亮红
    static let accentDeep = Color(hex: 0xFD433A).opacity(0.16)
    static let accentDeeper = Color(hex: 0xFD433A).opacity(0.12)
    static let bg = Color(hex: 0x0B0909)              // 中性暖黑，不是纯黑
    static let card = Color.white.opacity(0.07)       // 玻璃卡片
    static let cardHi = Color.white.opacity(0.11)     // 高一级玻璃
    static let tile = Color.white.opacity(0.07)
    static let text = Color.xdText                    // #F5F5F7
    static let text3 = Color.xdText3                  // #6C6C72
    static let sub = Color.xdSub                      // #9A9AA0
    static let hairline = Color.white.opacity(0.11)

    /// 品牌渐变：主按钮 / 关键卡片用，红 → 深红，保证不是一整片纯红
    static var accentGradient: LinearGradient {
        LinearGradient(colors: [Color(hex: 0xFF5F52), Color(hex: 0xE8392F)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 兼容旧页面的别名：红系并入品牌色，暂停 / 未解锁用琥珀，其余收进灰阶
    static let red = Color(hex: 0xF5A524)
    static let redDeep = Color(hex: 0xF5A524).opacity(0.12)
    static let yellow = Color(hex: 0xF5A524)
    static let yellowDeep = Color(hex: 0xF5A524).opacity(0.14)
}

/// 手表分页索引：控制页在首页左侧（首页往右滑进入控制页），默认显示首页
/// 0 训练控制 → 1 首页（默认）→ 2 可调速页 → 3 动作详情 → 4 呼吸 → 5 我的
/// 原「信息概览」（一排当日训练记录卡）已整体移除，不再占页。
enum WatchPage {
    static let control = 0
    static let home = 1
    static let weight = 2
    static let detail = 3
    static let breath = 4
    static let profile = 5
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

/// 全表统一背景：暖黑底 + 品牌红径向环境光 + 一层琥珀余光 + 虚焦光斑
/// （不再复用手机端的绿青环境光，避免手表通篇发绿）
struct WatchAmbientBackground: View {
    /// 0 = 首页明亮档，>0 = 压暗一档（控制页 / 详情 / 我的）
    var dim: Double = 0

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let h = max(geo.size.height, 1)
            let big = max(w, h)

            ZStack {
                Color(hex: 0x0B0909)

                LinearGradient(colors: [Color(hex: 0x1A1114).opacity(0.85),
                                        Color(hex: 0x0B0909),
                                        Color(hex: 0x080707)],
                               startPoint: .top, endPoint: .bottom)

                // 主光：品牌红，落点在画面上三分之一（压住饱和度，别整片红）
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: 0xFD433A).opacity(0.24),
                                                 Color(hex: 0xFD433A).opacity(0.0)],
                                         center: .center, startRadius: 0, endRadius: big * 0.52))
                    .frame(width: big, height: big)
                    .position(x: w * 0.5, y: h * 0.20)

                // 余光：琥珀，压在下缘，只做一点点暖
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: 0xF5A524).opacity(0.10),
                                                 Color(hex: 0xF5A524).opacity(0.0)],
                                         center: .center, startRadius: 0, endRadius: big * 0.42))
                    .frame(width: big * 0.9, height: big * 0.9)
                    .position(x: w * 0.15, y: h * 0.95)

                // 虚焦光斑：制造景深，不抢主体
                Circle()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: w * 0.34, height: w * 0.34)
                    .blur(radius: w * 0.14)
                    .position(x: w * 0.82, y: h * 0.12)

                Circle()
                    .fill(Color(hex: 0xFD433A).opacity(0.13))
                    .frame(width: w * 0.3, height: w * 0.3)
                    .blur(radius: w * 0.16)
                    .position(x: w * 0.12, y: h * 0.42)

                // 底部暗角，把内容收进画面
                LinearGradient(colors: [.clear, Color.black.opacity(0.45)],
                               startPoint: .center, endPoint: .bottom)

                Color.black.opacity(dim)
            }
            .frame(width: w, height: h)
        }
        .ignoresSafeArea()
    }
}

/// 首页 / 呼吸：品牌红环境光
struct WatchRadialBackground: View {
    var body: some View {
        WatchAmbientBackground()
    }
}

/// 控制页 / 详情 / 我的：同一套环境光，整体压暗一档
struct WatchDarkBackground: View {
    var body: some View {
        WatchAmbientBackground(dim: 0.22)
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
