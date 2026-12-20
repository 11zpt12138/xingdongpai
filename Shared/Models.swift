import Foundation

// MARK: - 用户资料

struct UserProfile: Codable, Equatable {
    var gender: String = "男"
    var age: Int = 28
    var height: Double = 175
    var weight: Double = 72
    var goal: String = "增肌"
    var targetWeight: Double = 70

    var bmi: Double {
        guard height > 0 else { return 0 }
        return weight / ((height / 100) * (height / 100))
    }

    /// 依据常见运动医学建议：男性必需脂肪 3-5%，健康 10-20%；女性必需 10-13%，健康 18-28%。
    var healthyBodyFatRange: ClosedRange<Double> {
        gender == "女" ? 18...28 : 10...20
    }

    var suggestedBodyFat: Double {
        gender == "女" ? 23 : 15
    }
}

// MARK: - 动作库

struct Exercise: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let target: String
    let equipment: String
    let met: Double
    let cue: String
    let breath: String
    let category: String
}

enum ExerciseLibrary {
    static let all: [Exercise] = [
        Exercise(id: "squat", name: "深蹲", target: "股四头肌 / 臀大肌", equipment: "杠铃", met: 6.0,
                 cue: "侧视保持躯干中立，膝盖沿脚尖方向下沉，臀部向后坐。", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "bench", name: "卧推", target: "胸大肌 / 肱三头肌", equipment: "卧推凳", met: 5.0,
                 cue: "肩胛后缩下沉，杠铃下放至乳头连线，前臂始终垂直地面。", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "deadlift", name: "硬拉", target: "竖脊肌 / 臀大肌", equipment: "杠铃", met: 6.0,
                 cue: "髋向后推，背部锁紧，杠铃贴腿上提，锁定后再站直。", breath: "拉起前吸气，锁定后呼气", category: "力量"),
        Exercise(id: "row", name: "划船", target: "背阔肌 / 菱形肌", equipment: "绳索", met: 5.0,
                 cue: "先肩胛后缩再拉肘，胸口挺起，避免用身体后仰借力。", breath: "拉开吸气，回收呼气", category: "力量"),
        Exercise(id: "ohp", name: "肩上推举", target: "三角肌 / 肱三头肌", equipment: "哑铃", met: 5.0,
                 cue: "核心收紧，肋骨不外翻，哑铃沿耳侧向上推。", breath: "上推前吸气，过头顶呼气", category: "力量"),
        Exercise(id: "pulldown", name: "高位下拉", target: "背阔肌", equipment: "下拉器", met: 5.0,
                 cue: "先沉肩再拉肘，胸口微挺，拉杆拉到锁骨位置。", breath: "下拉吸气，回放呼气", category: "力量"),
        Exercise(id: "legext", name: "腿屈伸", target: "股四头肌", equipment: "腿屈伸机", met: 4.5,
                 cue: "大腿贴稳坐垫，小腿缓慢伸直，顶端不要锁死膝盖。", breath: "伸直呼气，回放吸气", category: "力量"),
        Exercise(id: "plank", name: "平板支撑", target: "核心肌群", equipment: "瑜伽垫", met: 3.8,
                 cue: "侧视耳肩髋踝成一条线，臀部不塌不翘，收紧腹肌。", breath: "浅吸浅呼，保持节奏", category: "核心"),
        Exercise(id: "run", name: "跑步", target: "心肺 / 下肢", equipment: "跑步机", met: 9.0,
                 cue: "躯干略微前倾，落脚在身体重心下方，步频稳定。", breath: "两步一吸两步一呼", category: "有氧"),
        Exercise(id: "climb", name: "爬坡走", target: "心肺 / 臀腿", equipment: "坡度跑步机", met: 7.0,
                 cue: "身体略前倾但挺胸，步幅小、步频稳，别扶扶手。", breath: "两步一吸两步一呼", category: "有氧"),
        Exercise(id: "bike", name: "动感单车", target: "心肺 / 股四头肌", equipment: "单车", met: 8.0,
                 cue: "坐骨稳定，膝盖朝正前方，踩踏画圆而非只向下踩。", breath: "踩踏配合匀速呼吸", category: "有氧"),
        Exercise(id: "rower", name: "划船机", target: "心肺 / 全身", equipment: "划船机", met: 7.0,
                 cue: "腿蹬—髋转—手拉顺序连贯，回程手—髋—腿。", breath: "蹬腿呼气，回程吸气", category: "有氧")
    ]

    static func byID(_ id: String) -> Exercise? { all.first { $0.id == id } }

    static func recommended(for goal: String) -> [Exercise] {
        switch goal {
        case "减脂": return [all[8], all[9], all[7], all[0], all[5]]
        case "增肌": return [all[0], all[1], all[2], all[3], all[4]]
        case "塑形": return [all[0], all[7], all[6], all[5], all[10]]
        default: return Array(all.prefix(5))
        }
    }
}

// MARK: - 训练记录

struct WorkoutSet: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var exerciseID: String
    var reps: Int
    var weight: Double
    var kcal: Double
    var date: Date = Date()
}

struct CardioRecord: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var kind: String
    var seconds: Int
    var distanceKM: Double
    var kcal: Double
    var avgHR: Int
    var date: Date = Date()
}

struct ActiveSession: Codable, Equatable {
    var mode: String = "strength"
    var exerciseID: String?
    var cardioKind: String?
    var startedAt: Date = Date()
    var elapsed: TimeInterval = 0
    var setsDone: Int = 0
    var distanceKM: Double = 0
    var kcal: Double = 0
    var avgHR: Int = 0
    var lastHapticAt: Date?
}

// MARK: - 自定义每周训练计划

/// 计划里某个动作：沿用动作库 id，另存组数与次数
struct PlanItem: Codable, Equatable, Hashable {
    var exerciseID: String
    var sets: Int
    var reps: Int
}

/// 某一天的训练（title 选填，items 为空表示休息日）
struct PlanDay: Codable, Equatable {
    var title: String = ""
    var items: [PlanItem] = []
}

/// 用户自排的每周计划。days 下标 0=周一 … 6=周日（与原型一致）
struct MyPlan: Codable, Equatable {
    var on: Bool = false
    var days: [PlanDay] = Array(repeating: PlanDay(), count: 7)
}

/// 两端互传的完整快照。updatedAt 用于防止回环覆盖。
struct SyncPayload: Codable {
    var profile: UserProfile
    var sets: [WorkoutSet]
    var cardio: [CardioRecord]
    var active: ActiveSession?
    var isPro: Bool = false
    /// 吸气震动开关（手机与手表共用；旧存档没有该字段时按「开」处理）
    var hapticOn: Bool? = nil
    /// 自定义每周计划（旧存档没有该字段时按「未启用」处理）
    var myPlan: MyPlan? = nil
    /// 专业版试用开始时间（两端共用同一个起点）
    var trialStart: Date? = nil
    /// 当前版本的试用天数（TestFlight 30 天 / App Store 正式版 2 天），两端保持一致
    var trialDays: Int? = nil
    var updatedAt: Date = Date()
}

// MARK: - 有氧估算

/// 有氧训练实时估算：用动作 MET 与常见速度计算热量与距离（仅作训练参考）
enum CardioEstimator {
    static func met(_ kind: String) -> Double {
        switch kind {
        case "跑步": return 9.0
        case "爬坡走": return 7.0
        case "单车": return 8.0
        case "划船机": return 7.0
        default: return 7.0
        }
    }

    /// 估算时速（km/h）
    static func speedKMH(_ kind: String) -> Double {
        switch kind {
        case "跑步": return 8.0
        case "爬坡走": return 5.0
        case "单车": return 18.0
        case "划船机": return 9.0
        default: return 6.0
        }
    }

    static func metrics(kind: String, seconds: TimeInterval, weightKG: Double) -> (distanceKM: Double, kcal: Double) {
        let minutes = max(0, seconds) / 60.0
        let kcal = met(kind) * max(weightKG, 1) * 0.0175 * minutes
        let distance = speedKMH(kind) * max(0, seconds) / 3600.0
        return (distance, kcal)
    }
}

extension MyPlan {
    /// 周一=0。把 Date 换算成原型里的 0–6 下标
    static func dayIndex(for date: Date = Date()) -> Int {
        let w = Calendar.current.component(.weekday, from: date) // 周日=1
        return (w + 5) % 7
    }

    var hasAnyTraining: Bool { days.contains { !$0.items.isEmpty } }

    func todayItems(_ date: Date = Date()) -> [PlanItem] {
        guard on else { return [] }
        let i = Self.dayIndex(for: date)
        guard days.indices.contains(i) else { return [] }
        return days[i].items
    }

    func todayTitle(_ date: Date = Date()) -> String {
        let i = Self.dayIndex(for: date)
        guard days.indices.contains(i) else { return "" }
        let t = days[i].title.trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? "我的计划 · 今天" : t
    }
}

let MYPLAN_DOW = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

extension Exercise {
    /// 动作要点列表：把 cue 按标点拆成短句，再补上呼吸节奏（对应原型 guideFor 的多条 cues）
    var cueList: [String] {
        var out = cue
            .split(whereSeparator: { "，,；;。".contains($0) })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if !breath.isEmpty { out.append("呼吸：" + breath) }
        return out
    }
}

// MARK: - 统计

enum Stats {
    static func kcalToday(_ sets: [WorkoutSet], _ cardio: [CardioRecord]) -> Double {
        let cal = Calendar.current
        let today = sets.filter { cal.isDateInToday($0.date) }.reduce(0) { $0 + $1.kcal }
        let run = cardio.filter { cal.isDateInToday($0.date) }.reduce(0) { $0 + $1.kcal }
        return today + run
    }

    static func kcalWeek(_ sets: [WorkoutSet], _ cardio: [CardioRecord]) -> Double {
        guard let start = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start else { return 0 }
        let s = sets.filter { $0.date >= start }.reduce(0) { $0 + $1.kcal }
        let c = cardio.filter { $0.date >= start }.reduce(0) { $0 + $1.kcal }
        return s + c
    }

    static func distanceToday(_ cardio: [CardioRecord]) -> Double {
        cardio.filter { Calendar.current.isDateInToday($0.date) }.reduce(0) { $0 + $1.distanceKM }
    }

    static func trainedDays(_ sets: [WorkoutSet], _ cardio: [CardioRecord], year: Int = Calendar.current.component(.year, from: Date())) -> Set<Int> {
        var result = Set<Int>()
        let cal = Calendar.current
        for s in sets where cal.component(.year, from: s.date) == year { result.insert(cal.ordinality(of: .day, in: .year, for: s.date)!) }
        for c in cardio where cal.component(.year, from: c.date) == year { result.insert(cal.ordinality(of: .day, in: .year, for: c.date)!) }
        return result
    }
}
