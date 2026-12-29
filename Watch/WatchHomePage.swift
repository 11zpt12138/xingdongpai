import SwiftUI
import Combine

// MARK: - 首页（图 2）：当前运动项目大图 + 左上动作库 + 右上计时器 + 底部控制 / 播放 / 静音

struct WatchHomePage: View {
    @EnvironmentObject private var data: DataStore
    @Binding var page: Int
    @AppStorage("watch.currentExerciseID") private var pickedID = ""
    @State private var showLibrary = false
    @State private var showTimer = false
    @State private var showLock = false

    private var locked: Bool { !data.hasFullAccess }
    private var exercise: Exercise { WatchWorkout.currentExercise(data: data, pickedID: pickedID) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let play = min(74, max(46, min(w * 0.35, h * 0.30)))
            let small = min(46, max(44, h * 0.22))
            let iconSize = min(40, max(26, h * 0.17))

            ZStack {
                WatchRadialBackground()

                VStack(spacing: 0) {
                    HStack {
                        WatchGlassCircleButton(icon: "list.bullet", size: small, accessibility: "动作库") {
                            showLibrary = true
                        }
                        Spacer()
                        WatchGlassCircleButton(icon: "timer", size: small, accessibility: "计时器") {
                            showTimer = true
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.top, 2)

                    Spacer(minLength: 2)

                    VStack(spacing: 2) {
                        Image(systemName: WatchWorkout.projectIcon(data: data, exercise: exercise))
                            .font(.system(size: iconSize, weight: .semibold))
                            .foregroundStyle(WatchTheme.accent)
                            .shadow(color: WatchTheme.accent.opacity(0.5), radius: 9)
                            .frame(height: iconSize * 1.08)

                        Text(WatchWorkout.projectTitle(data: data, exercise: exercise))
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                            .multilineTextAlignment(.center)

                        subline
                    }
                    .padding(.horizontal, 6)

                    Spacer(minLength: 4)

                    HStack(alignment: .center, spacing: max(8, w * 0.055)) {
                        // 左：控制类小圆钮 → 训练控制页（首页左侧一页，右滑可达）
                        WatchGlassCircleButton(icon: "slider.horizontal.3", size: small, accessibility: "训练控制页") {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { page = WatchPage.control }
                        }

                        // 中：最大荧光绿播放钮
                        playButton(size: play)

                        // 右：静音（吸气震动开关）
                        WatchGlassCircleButton(
                            icon: data.hapticOn ? "speaker.wave.2.fill" : "speaker.slash.fill",
                            size: small,
                            tint: data.hapticOn ? .white.opacity(0.88) : WatchTheme.accent,
                            active: !data.hapticOn,
                            accessibility: data.hapticOn ? "静音" : "取消静音"
                        ) {
                            data.setHaptic(!data.hapticOn)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 14)
                }
                .padding(.horizontal, 6)
            }
        }
        .sheet(isPresented: $showLibrary) {
            WatchExercisePickerSheet(currentID: exercise.id) { ex in
                pickedID = ex.id
                if data.active?.mode == "strength", data.hasFullAccess {
                    data.startStrength(exerciseID: ex.id)
                }
            }
        }
        .sheet(isPresented: $showTimer) {
            WatchTimerSheet()
        }
        .trialLockAlert($showLock, detail: WatchLock.detail)
    }

    @ViewBuilder
    private var subline: some View {
        if locked {
            HStack(spacing: 3) {
                Image(systemName: "lock.fill").font(.system(size: 8.5, weight: .bold))
                Text("试用已结束 · 只读模式")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
            }
            .foregroundColor(WatchTheme.yellow)
            .lineLimit(1)
        } else if let a = data.active {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let secs = Int(a.activeSeconds(at: ctx.date))
                Text("\(a.isPaused ? "已暂停" : "训练中") · \(Formatters.mmss(secs)) · \(exercise.name)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(a.isPaused ? WatchTheme.accent : WatchTheme.sub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }
        } else {
            Text("今日计划 · \(exercise.name)")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(WatchTheme.sub)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func playButton(size: CGFloat) -> some View {
        let active = data.active
        let paused = active?.isPaused == true
        let icon: String = locked ? "lock.fill" : (active == nil ? "play.fill" : (paused ? "play.fill" : "pause.fill"))
        let colors: [Color] = locked
            ? [WatchTheme.cardHi, WatchTheme.card]
            : [WatchTheme.accentHi, WatchTheme.accent]

        return Button {
            if locked {
                showLock = true
                return
            }
            if let a = active {
                if a.isPaused { data.resumeSession() } else { data.pauseSession() }
            } else {
                data.startStrength(exerciseID: exercise.id)
                Haptics.success()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(Circle().stroke(Color.white.opacity(0.26), lineWidth: 1))
                Image(systemName: icon)
                    .font(.system(size: size * 0.38, weight: .heavy))
                    .foregroundColor(.white)
                    .opacity(locked ? 0.8 : 1)
                    .offset(x: icon == "play.fill" ? 2 : 0)
            }
            .frame(width: size, height: size)
            .background(
                Circle()
                    .fill(WatchTheme.accent.opacity(locked ? 0.06 : 0.22))
                    .frame(width: size * 1.36, height: size * 1.36)
                    .blur(radius: 10)
            )
            .contentShape(Circle())
        }
        .buttonStyle(WatchTileButtonStyle())
        .trialLockDimmed(locked)
        .accessibilityLabel(locked ? "开始训练，试用已结束，解锁后继续训练"
                            : (active == nil ? "开始训练" : (paused ? "继续训练" : "暂停训练")))
    }
}

// MARK: - 动作库 Sheet：部位导航 + 可滚动列表（Digital Crown）

struct WatchExercisePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let currentID: String
    let onPick: (Exercise) -> Void

    @State private var group = "全部"

    private var list: [Exercise] {
        group == "全部" ? ExerciseLibrary.all : ExerciseLibrary.inGroup(group)
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text("动作库")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer(minLength: 0)
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressablePlainStyle())
                .accessibilityLabel("关闭动作库")
            }
            .padding(.leading, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(ExerciseLibrary.bodyParts, id: \.self) { g in
                        let on = group == g
                        let count = g == "全部" ? ExerciseLibrary.all.count : ExerciseLibrary.inGroup(g).count
                        Button {
                            group = g
                        } label: {
                            Text("\(g) \(count)")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundColor(on ? .white : .white.opacity(0.82))
                                .padding(.horizontal, 9)
                                .frame(height: 30)
                                .background(Capsule().fill(on ? WatchTheme.accent : Color.white.opacity(0.08)))
                                .frame(height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressablePlainStyle())
                        .accessibilityLabel("部位 \(g)，\(count) 个动作")
                    }
                }
                .padding(.horizontal, 2)
            }
            .frame(height: 44)

            ScrollView {
                LazyVStack(spacing: 5) {
                    ForEach(list) { ex in
                        Button {
                            onPick(ex)
                            dismiss()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: WatchWorkout.icon(for: ex))
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(ex.id == currentID ? WatchTheme.accent : .white.opacity(0.75))
                                    .frame(width: 20)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(ex.name)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.72)
                                    Text("\(ex.group) · \(ex.equipment)")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(WatchTheme.sub)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                                if ex.id == currentID {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(WatchTheme.accent)
                                }
                            }
                            .padding(.horizontal, 8)
                            .frame(minHeight: 44)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(ex.id == currentID ? WatchTheme.accent.opacity(0.14) : Color.white.opacity(0.05))
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressablePlainStyle())
                    }
                }
                .padding(.horizontal, 2)
                .padding(.bottom, 6)
            }
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 4)
        .background(WatchDarkBackground())
    }
}

// MARK: - 计时器 Sheet：Digital Crown 调分钟 + 倒计时

struct WatchTimerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var minutes: Double = 1
    @State private var remaining: Int?
    @State private var endAt: Date?
    @State private var running = false
    @State private var done = false
    @State private var totalSeconds = 60

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var display: Int { remaining ?? Int(minutes) * 60 }
    private var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(1, max(0, Double(display) / Double(totalSeconds)))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    Text("计时器")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer(minLength: 0)
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressablePlainStyle())
                    .accessibilityLabel("关闭计时器")
                }

                ZStack {
                    Circle().stroke(Color.white.opacity(0.12), lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(WatchTheme.accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(Formatters.mmss(display))
                        .font(.system(size: 21, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                        .padding(.horizontal, 4)
                }
                .frame(width: 92, height: 92)
                .padding(.top, 2)

                if endAt == nil && !running {
                    HStack(spacing: 8) {
                        stepButton("minus", label: "减少一分钟") {
                            minutes = max(1, minutes - 1)
                            if remaining == nil { totalSeconds = Int(minutes) * 60 }
                        }
                        VStack(spacing: 0) {
                            Text("\(Int(minutes))")
                                .font(.system(size: 20, weight: .heavy, design: .rounded))
                                .foregroundColor(WatchTheme.accent)
                            Text("分钟")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(WatchTheme.sub)
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .focusable()
                        .digitalCrownRotation($minutes, from: 1, through: 60, by: 1,
                                              sensitivity: .medium, isContinuous: true, isHapticFeedbackEnabled: true)
                        .onChange(of: minutes) { _, newValue in
                            if remaining == nil {
                                totalSeconds = Int(newValue) * 60
                                done = false
                            }
                        }
                        stepButton("plus", label: "增加一分钟") {
                            minutes = min(60, minutes + 1)
                            if remaining == nil { totalSeconds = Int(minutes) * 60 }
                        }
                    }
                }

                HStack(spacing: 6) {
                    Button {
                        toggle()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: running ? "pause.fill" : "play.fill")
                            Text(running ? "暂停" : (remaining == 0 ? "重新开始" : "开始"))
                        }
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                    }
                    .buttonStyle(WatchPrimaryButtonStyle(fill: running ? WatchTheme.yellow : WatchTheme.accent, fg: running ? .black : .white))

                    Button {
                        reset()
                    } label: {
                        Text("重置")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .frame(width: 58, height: 44)
                    }
                    .buttonStyle(WatchSecondaryButtonStyle())
                }

                if done {
                    Text("时间到 · 已震动提醒")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(WatchTheme.accent)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)
        }
        .background(WatchDarkBackground())
        .onReceive(ticker) { _ in tick() }
    }

    private func stepButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.08)))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressablePlainStyle())
        .accessibilityLabel(label)
    }

    private func toggle() {
        if running {
            if let end = endAt {
                remaining = max(0, Int(ceil(end.timeIntervalSinceNow)))
            }
            running = false
            endAt = nil
            Haptics.tap()
            return
        }
        if remaining == 0 {
            remaining = nil
            done = false
            totalSeconds = Int(minutes) * 60
        }
        let total = remaining ?? (Int(minutes) * 60)
        let secs = max(1, total)
        totalSeconds = secs
        remaining = secs
        endAt = Date().addingTimeInterval(Double(secs))
        running = true
        done = false
        Haptics.tap()
    }

    private func reset() {
        running = false
        endAt = nil
        remaining = nil
        done = false
        totalSeconds = Int(minutes) * 60
        Haptics.tap()
    }

    private func tick() {
        guard running, let end = endAt else { return }
        let left = max(0, Int(ceil(end.timeIntervalSinceNow)))
        if left != remaining { remaining = left }
        if left <= 0 {
            running = false
            endAt = nil
            remaining = 0
            done = true
            Haptics.success()
        }
    }
}
