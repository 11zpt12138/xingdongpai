#if os(iOS)
import ActivityKit
import Foundation

/// 训练进行中时启动/更新/结束 Live Activity，让灵动岛与锁屏持续显示训练状态。
final class WorkoutLiveActivityManager {
    static let shared = WorkoutLiveActivityManager()

    private var current: Activity<WorkoutActivityAttributes>?

    private init() {}

    /// 根据当前训练状态同步灵动岛：有训练就启动/更新，没有训练就结束。
    func sync(active: ActiveSession?, heartRate: Int) {
        guard let active else {
            endAll()
            return
        }

        let kind: String
        if active.mode == "cardio" {
            kind = active.cardioKind ?? "跑步"
        } else {
            kind = active.exerciseID.flatMap { ExerciseLibrary.byID($0)?.name } ?? "力量训练"
        }

        let state = WorkoutActivityAttributes.ContentState(
            startedAt: active.startedAt,
            kind: kind,
            mode: active.mode,
            kcal: active.kcal,
            distanceKM: active.distanceKM,
            heartRate: heartRate,
            setsDone: active.setsDone
        )
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600))

        if let current {
            Task { await current.update(content) }
            return
        }
        if let existing = Activity<WorkoutActivityAttributes>.activities.first {
            current = existing
            Task { await existing.update(content) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        do {
            let activity = try Activity<WorkoutActivityAttributes>.request(
                attributes: WorkoutActivityAttributes(title: "训练进行中"),
                content: content,
                pushType: nil
            )
            current = activity
        } catch {
            // 实时活动被系统或用户关闭时静默降级，不影响训练记录
        }
    }

    /// 结束全部训练实时活动
    func end() {
        endAll()
    }

    private func endAll() {
        current = nil
        let activities = Activity<WorkoutActivityAttributes>.activities
        guard !activities.isEmpty else { return }
        Task {
            for activity in activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
#endif
