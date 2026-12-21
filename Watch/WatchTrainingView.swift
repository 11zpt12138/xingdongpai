import SwiftUI

/// 手表训练进行中：三页「训练 / 呼吸 / 数据」（与原型 watchBody 的 WU.page 三页一致）
/// 点底部胶囊或上下滑切换；左右滑不动，避免误触。
struct WatchTrainingView: View {
    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    @EnvironmentObject var sync: WatchSync

    @State private var page: WatchPage = .train
    @State private var showTrialLock = false
    @StateObject private var engine = BreathEngine()

    private var locked: Bool { !data.hasFullAccess }

    private var current: Exercise {
        if let id = data.active?.exerciseID, let ex = ExerciseLibrary.byID(id) { return ex }
        // 未开始时：按今日计划（启用我的计划则用我的计划，否则系统推荐）显示第一个动作
        if let first = data.todayPlan.items.first, let ex = ExerciseLibrary.byID(first.exerciseID) {
            return ex
        }
        return ExerciseLibrary.all[0]
    }

    private var breathMode: BreathMode {
        current.category == "有氧" ? .cardio : .strength
    }

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()

                if data.active != nil, data.hasFullAccess {
                    VStack(spacing: 5) {
                        Group {
                            switch page {
                            case .train:
                                WatchTrainPage(exercise: current)
                                    .id(current.id)
                            case .breath:
                                if data.hasFullAccess {
                                    WatchBreathPage(engine: engine, hapticOn: data.hapticOn)
                                } else {
                                    VStack(spacing: 5) {
                                        Image(systemName: "lock.fill").font(.title3).foregroundColor(.xdRedLite)
                                        Text("专业版试用已结束").font(.caption.bold()).foregroundColor(.xdText)
                                        Text("请在 iPhone 解锁专业版").font(.caption2).foregroundColor(.xdSub)
                                    }
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                }
                            case .stats:
                                WatchStatsPage(exercise: current)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                        WatchPagerBar(page: $page)
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 2)
                    .padding(.bottom, 4)
                    .contentShape(Rectangle())
                    .gesture(swipeGesture)
                    .onChange(of: page) { _, newPage in
                        syncEngine(newPage)
                    }
                } else {
                    idleView
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .heartRateAlert()
            .trialLockAlert($showTrialLock,
                            detail: "请在 iPhone 的「我的」里解锁专业版（¥2 买断永久），解锁后即可继续训练并记录。")
        }
        .onAppear { syncEngine(page) }
        .onDisappear {
            engine.stop()
            WatchRuntimeSession.shared.stop()
        }
        .onChange(of: data.active != nil) { _, active in
            if active {
                syncEngine(page)
            } else {
                page = .train
                engine.stop()
                WatchRuntimeSession.shared.stop()
            }
        }
    }

    /// 上下滑切页：上滑下一页（训练→呼吸→数据），下滑上一页
    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { v in
                guard abs(v.translation.height) > abs(v.translation.width),
                      abs(v.translation.height) > 36 else { return }
                let all = WatchPage.allCases
                guard let i = all.firstIndex(of: page) else { return }
                let next = v.translation.height < 0 ? min(i + 1, all.count - 1) : max(i - 1, 0)
                guard next != i else { return }
                page = all[next]
            }
    }

    private func syncEngine(_ p: WatchPage) {
        if p == .breath, data.active != nil, data.hasFullAccess {
            // 呼吸页显示期间申请延长运行时：息屏 / 落腕后仍按节拍震动
            WatchRuntimeSession.shared.start()
            engine.onInhale = {
                // 吸气瞬间：开关打开才震动；关闭后节拍与计时照常
                if data.hapticOn { Haptics.inhale() }
            }
            engine.start(mode: breathMode)
        } else {
            engine.stop()
            WatchRuntimeSession.shared.stop()
        }
    }

    // MARK: - 未开始训练

    private var idleView: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill").foregroundColor(.xdRed)
                Text(health.heartRate > 0 ? "\(health.heartRate)" : "--")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.xdText)
                Text("bpm")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.xdSub)
                Spacer()
                Circle()
                    .fill(sync.isReachable ? Color.green : Color.xdSub)
                    .frame(width: 6, height: 6)
            }

            Spacer(minLength: 0)

            VStack(spacing: 3) {
                Text(current.name)
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundColor(.xdText)
                if locked {
                    HStack(spacing: 3) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.xdAmber)
                        Text("试用已结束 · 只读模式")
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .foregroundColor(.xdAmber)
                    }
                    Text(TrialLock.message)
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.xdSub)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                } else {
                    Text(current.category == "有氧" ? "有氧 · 心率与公里实时同步" : "力量 · 组数与心率实时同步")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(.xdSub)
                }
            }

            Spacer(minLength: 0)

            Button {
                if locked {
                    showTrialLock = true
                    return
                }
                data.startStrength(exerciseID: current.id)
                page = .train
                syncEngine(.train)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: locked ? "lock.fill" : "play.fill")
                    Text("开始训练")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellyButtonStyle(tint: locked ? .xdCard2 : .xdRed))
            .trialLockDimmed(locked)
            .accessibilityLabel(locked ? "开始训练，试用已结束，解锁后继续训练" : "开始训练")
        }
        .padding(.horizontal, 10)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }
}
