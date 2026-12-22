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
            let gap: CGFloat = w > 190 ? 8 : 6
            let topInset: CGFloat = 48
            let bottomInset: CGFloat = 6
            // 约屏宽 44%，同时保证 2×2 在可用高度内垂直居中
            let tileW = w * 0.44
            let tileH = (h - topInset - bottomInset - gap) / 2
            let tile = max(48, min(tileW, tileH))
            let radius = min(24, tile * 0.28)

            ZStack {
                WatchDarkBackground().ignoresSafeArea()

                VStack(spacing: 0) {
                    header
                        .padding(.top, 22)
                        .padding(.horizontal, 16)

                    Spacer(minLength: 0)

                    if active == nil {
                        emptyState
                    } else {
                        VStack(spacing: gap) {
                            HStack(spacing: gap) {
                                tileButton(title: "结束",
                                           sub: nil,
                                           icon: "xmark",
                                           bg: WatchTheme.redDeep,
                                           fg: WatchTheme.red,
                                           size: tile, radius: radius,
                                           dimmed: locked) {
                                    tapEnd()
                                }
                                tileButton(title: paused ? "继续" : "暂停",
                                           sub: nil,
                                           icon: paused ? "arrow.clockwise" : "pause.fill",
                                           bg: WatchTheme.yellowDeep,
                                           fg: WatchTheme.yellow,
                                           size: tile, radius: radius,
                                           dimmed: locked) {
                                    tapPause()
                                }
                            }
                            HStack(spacing: gap) {
                                tileButton(title: "新训练",
                                           sub: nil,
                                           icon: "plus",
                                           bg: WatchTheme.tile,
                                           fg: Color.white.opacity(0.92),
                                           size: tile, radius: radius,
                                           dimmed: locked) {
                                    tapNew()
                                }
                                tileButton(title: "分段",
                                           sub: "下一组",
                                           icon: "1.circle",
                                           bg: WatchTheme.tile,
                                           fg: Color.white.opacity(0.92),
                                           size: tile, radius: radius,
                                           dimmed: locked) {
                                    tapSegment()
                                }
                            }
                        }
                    }

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                if let praise {
                    VStack {
                        PraiseBanner(praise: praise, compact: true)
                            .padding(.horizontal, 8)
                            .padding(.top, 46)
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
                            .padding(.bottom, 6)
                    }
                    .transition(.opacity)
                    .zIndex(2)
                }
            }
        }
        .ignoresSafeArea()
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

    // MARK: - 顶部：系统时间（watchOS 右上）+ 绿色状态（左上）

    private var header: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(statusColor)
                .frame(width: 6, height: 6)
            Text(statusText)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(statusColor)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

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

    // MARK: - 空状态（没有进行中的训练时，不显示一排灰按钮）

    private var emptyState: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill((locked ? WatchTheme.yellow : WatchTheme.neon).opacity(0.12))
                    .frame(width: 56, height: 56)
                Image(systemName: locked ? "lock.fill" : "figure.strengthtraining.functional")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(locked ? WatchTheme.yellow : WatchTheme.neon)
            }

            VStack(spacing: 3) {
                Text("暂无进行中的训练")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(locked ? "试用已结束 · 只读模式" : "回到首页选择项目，点绿色播放键开始")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(locked ? WatchTheme.yellow : WatchTheme.sub)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }

            Button {
                Haptics.tap()
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    page = WatchPage.home
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "house.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text("去首页开始")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 44)
            }
            .buttonStyle(WatchPrimaryButtonStyle())
            .accessibilityLabel("去首页开始训练")
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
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
