import SwiftUI

/// 训练控制页（图 1，仿系统 Workout 暂停页）：2×2 大圆角方块
/// 左上深红「结束」/ 右上暗黄「暂停·继续」/ 左下深灰「新训练」/ 右下深灰「分段（下一组）」
struct WatchControlPage: View {
    @EnvironmentObject private var data: DataStore
    @EnvironmentObject private var health: HealthKitManager
    @Binding var page: Int
    @AppStorage("watch.currentExerciseID") private var pickedID = ""

    @State private var alert: ControlAlert?
    @State private var praise: LiftPraise?
    @State private var praiseWork: DispatchWorkItem?
    @State private var banner: String?
    @State private var bannerWork: DispatchWorkItem?
    @State private var cardioLaps = 0

    private enum ControlAlert: Identifiable {
        case end, new, lock
        var id: String {
            switch self {
            case .end: return "end"
            case .new: return "new"
            case .lock: return "lock"
            }
        }
        var title: String {
            switch self {
            case .end: return "结束训练？"
            case .new: return "开始新训练？"
            case .lock: return TrialLock.message
            }
        }
        var message: String {
            switch self {
            case .end: return "将结束本次训练并保存记录，结束后请拉伸放松。"
            case .new: return "当前训练尚未结束，开始新训练会先结束并保存当前训练。"
            case .lock: return WatchLock.detail
            }
        }
    }

    private var locked: Bool { !data.hasFullAccess }
    private var active: ActiveSession? { data.active }
    private var paused: Bool { active?.isPaused == true }
    private var exercise: Exercise { WatchWorkout.currentExercise(data: data, pickedID: pickedID) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let gap: CGFloat = 6
            let headerH: CGFloat = 22
            let tile = max(48, min(w * 0.44, (h - headerH - gap - 10) / 2))
            let radius = min(24, tile * 0.30)

            ZStack {
                WatchDarkBackground().ignoresSafeArea()

                VStack(spacing: gap) {
                    header
                        .frame(height: headerH)

                    VStack(spacing: gap) {
                        HStack(spacing: gap) {
                            tileButton(title: "结束",
                                       sub: active == nil ? "未开始" : nil,
                                       icon: "xmark",
                                       bg: WatchTheme.redDeep,
                                       fg: WatchTheme.red,
                                       size: tile, radius: radius,
                                       dimmed: locked || active == nil) {
                                tapEnd()
                            }
                            tileButton(title: paused ? "继续" : "暂停",
                                       sub: active == nil ? "未开始" : nil,
                                       icon: paused ? "arrow.clockwise" : "pause.fill",
                                       bg: WatchTheme.yellowDeep,
                                       fg: WatchTheme.yellow,
                                       size: tile, radius: radius,
                                       dimmed: locked || active == nil) {
                                tapPause()
                            }
                        }
                        HStack(spacing: gap) {
                            tileButton(title: "新训练",
                                       sub: nil,
                                       icon: "plus",
                                       bg: WatchTheme.tile,
                                       fg: Color(hex: 0xE8E8ED),
                                       size: tile, radius: radius,
                                       dimmed: locked) {
                                tapNew()
                            }
                            tileButton(title: "分段",
                                       sub: "下一组",
                                       icon: "1.circle",
                                       bg: WatchTheme.tile,
                                       fg: Color(hex: 0xE8E8ED),
                                       size: tile, radius: radius,
                                       dimmed: locked || active == nil) {
                                tapSegment()
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.horizontal, 6)
                .padding(.top, 2)

                if let praise {
                    VStack {
                        PraiseBanner(praise: praise, compact: true)
                            .padding(.horizontal, 8)
                            .padding(.top, 2)
                        Spacer()
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(3)
                }

                if let banner {
                    VStack {
                        Spacer()
                        Text(banner)
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.black.opacity(0.72)))
                            .overlay(Capsule().stroke(WatchTheme.neon.opacity(0.35), lineWidth: 1))
                            .padding(.horizontal, 8)
                            .padding(.bottom, 4)
                    }
                    .transition(.opacity)
                    .zIndex(2)
                }
            }
        }
        .alert(alert?.title ?? "", isPresented: Binding(
            get: { alert != nil },
            set: { if !$0 { alert = nil } }
        )) {
            if let alert {
                switch alert {
                case .end:
                    Button("结束训练", role: .destructive) { endWorkout() }
                    Button("取消", role: .cancel) { self.alert = nil }
                case .new:
                    Button("结束当前并开始新训练") { startNewAfterConfirm() }
                    Button("取消", role: .cancel) { self.alert = nil }
                case .lock:
                    Button("知道了", role: .cancel) { self.alert = nil }
                }
            }
        } message: {
            Text(alert?.message ?? "")
        }
    }

    // MARK: - 顶部：系统时间 + 绿色状态

    private var header: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            HStack(spacing: 6) {
                Text(Self.clockFormatter.string(from: ctx.date))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white.opacity(0.9))
                Spacer(minLength: 2)
                HStack(spacing: 4) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                    Text(statusText)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(statusColor)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private static let clockFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private var statusText: String {
        if locked { return "只读模式" }
        if let a = active { return a.isPaused ? "已暂停" : "训练中" }
        return "待开始"
    }

    private var statusColor: Color {
        if locked { return WatchTheme.yellow }
        if active != nil { return WatchTheme.neon }
        return WatchTheme.sub
    }

    // MARK: - 2×2 大按钮

    private func tileButton(title: String, sub: String?, icon: String, bg: Color, fg: Color,
                            size: CGFloat, radius: CGFloat, dimmed: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: size * 0.27, weight: .bold))
                Text(title)
                    .font(.system(size: size * 0.18, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let sub {
                    Text(sub)
                        .font(.system(size: max(8, size * 0.10), weight: .semibold, design: .rounded))
                        .opacity(0.65)
                        .lineLimit(1)
                }
            }
            .foregroundColor(fg)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
        .buttonStyle(WatchTileButtonStyle())
        .opacity(dimmed ? 0.42 : 1)
        .saturation(dimmed ? 0.25 : 1)
        .accessibilityLabel(sub == nil ? title : "\(title)（\(sub!)）")
    }

    // MARK: - 交互

    private func tapEnd() {
        if locked { alert = .lock; return }
        guard active != nil else {
            flash("当前没有进行中的训练")
            return
        }
        alert = .end
    }

    private func tapPause() {
        if locked { alert = .lock; return }
        guard active != nil else {
            flash("请先开始训练")
            return
        }
        data.togglePause()
        Haptics.tap()
    }

    private func tapNew() {
        if locked { alert = .lock; return }
        if active != nil {
            alert = .new
            return
        }
        startNewNow()
    }

    private func startNewAfterConfirm() {
        guard !locked else { alert = .lock; return }
        if let a = active {
            health.saveWorkout(session: a)
            data.finishSession()
        }
        startNewNow()
    }

    private func startNewNow() {
        guard !locked else { alert = .lock; return }
        data.startNewStrength(exerciseID: exercise.id)
        cardioLaps = 0
        Haptics.success()
        flash("新训练已开始")
    }

    private func endWorkout() {
        guard !locked else { alert = .lock; return }
        guard let a = active else { return }
        health.saveWorkout(session: a)
        if a.mode == "cardio" {
            _ = data.finishCardio()
        } else {
            data.finishSession()
        }
        cardioLaps = 0
        Haptics.success()
        flash("已结束 · 记得拉伸放松")
    }

    private func tapSegment() {
        if locked { alert = .lock; return }
        guard let a = active else {
            flash("请先开始训练")
            return
        }
        if a.mode == "cardio" {
            cardioLaps += 1
            Haptics.tap()
            flash("第 \(cardioLaps) 段 · \(Formatters.mmss(Int(a.activeSeconds())))")
            return
        }
        let ex = exercise
        let d = WatchWorkout.defaultSet(data: data, exercise: ex)
        if let p = data.addSet(exerciseID: ex.id, reps: d.reps, weight: d.weight) {
            showPraise(p)
        } else {
            Haptics.success()
        }
        flash("已记 1 组 · \(Formatters.weight(d.weight))kg × \(d.reps)")
    }

    private func showPraise(_ p: LiftPraise) {
        praiseWork?.cancel()
        Haptics.praise()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { praise = p }
        let work = DispatchWorkItem {
            withAnimation(.easeOut(duration: 0.22)) { praise = nil }
        }
        praiseWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: work)
    }

    private func flash(_ text: String) {
        bannerWork?.cancel()
        withAnimation(.easeOut(duration: 0.16)) { banner = text }
        let work = DispatchWorkItem {
            withAnimation(.easeIn(duration: 0.2)) { banner = nil }
        }
        bannerWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }
}
