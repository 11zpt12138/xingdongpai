#if os(iOS)
import ActivityKit
import Foundation

/// 训练进行中的灵动岛 / 锁屏实时活动数据（App 与 Widget 扩展共用）
struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var startedAt: Date
        var kind: String
        var mode: String
        var kcal: Double
        var distanceKM: Double
        var heartRate: Int
        var setsDone: Int
    }

    var title: String
}
#endif
