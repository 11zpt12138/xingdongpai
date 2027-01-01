import Foundation

// MARK: - 用户资料

struct UserProfile: Codable, Equatable {
    var gender: String = "男"
    var age: Int = 28
    var height: Double = 175
    var weight: Double = 72
    var goal: String = "增肌"
    var targetWeight: Double = 70
    /// 系统训练阶段：新手 / 进阶 / 高级（与 BMI 分级一起决定今日推荐计划）
    var trainingLevel: String = TrainingLevel.beginner.rawValue

    var bmi: Double {
        guard height > 0 else { return 0 }
        return weight / ((height / 100) * (height / 100))
    }

    /// 当前阶段（容错：旧存档或异常值回落到新手）
    var level: TrainingLevel {
        TrainingLevel(rawValue: trainingLevel) ?? .beginner
    }

    /// 当前 BMI 分级（中国成人标准）
    var bmiCategory: BMICategory {
        BMICategory(bmi: bmi)
    }

    /// 依据常见运动医学建议：男性必需脂肪 3-5%，健康 10-20%；女性必需 10-13%，健康 18-28%。
    var healthyBodyFatRange: ClosedRange<Double> {
        gender == "女" ? 18...28 : 10...20
    }

    var suggestedBodyFat: Double {
        gender == "女" ? 23 : 15
    }
}

// 旧存档（没有 trainingLevel 字段）保持兼容：缺失时回落到「新手」，不清空用户资料
extension UserProfile {
    private enum CodingKeys: String, CodingKey {
        case gender, age, height, weight, goal, targetWeight, trainingLevel
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        gender = try c.decodeIfPresent(String.self, forKey: .gender) ?? "男"
        age = try c.decodeIfPresent(Int.self, forKey: .age) ?? 28
        height = try c.decodeIfPresent(Double.self, forKey: .height) ?? 175
        weight = try c.decodeIfPresent(Double.self, forKey: .weight) ?? 72
        goal = try c.decodeIfPresent(String.self, forKey: .goal) ?? "增肌"
        targetWeight = try c.decodeIfPresent(Double.self, forKey: .targetWeight) ?? 70
        trainingLevel = try c.decodeIfPresent(String.self, forKey: .trainingLevel)
            ?? TrainingLevel.beginner.rawValue
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(gender, forKey: .gender)
        try c.encode(age, forKey: .age)
        try c.encode(height, forKey: .height)
        try c.encode(weight, forKey: .weight)
        try c.encode(goal, forKey: .goal)
        try c.encode(targetWeight, forKey: .targetWeight)
        try c.encode(trainingLevel, forKey: .trainingLevel)
    }
}

// MARK: - 动作库

struct Exercise: Identifiable, Hashable, Codable {
    let id: String
    /// 部位分类：胸 / 背 / 肩 / 臂 / 腿 / 臀 / 核心 / 有氧
    let group: String
    let name: String
    let target: String
    let equipment: String
    let met: Double
    let cue: String
    let breath: String
    let category: String
}

enum ExerciseLibrary {
/// 完整动作库：100% 来自开源 TalktoFit 全量 684 个动作（MIT，男模）。
    /// 旧的 200 个自建/映射动作已全部下架，见 LegacyExerciseMap 的回退映射。
    static let all: [Exercise] = ExerciseCatalog.all

    /// 训练页与计划选择页的部位筛选顺序
    static let bodyParts: [String] = ["全部", "胸", "背", "肩", "臂", "腿", "臀", "核心", "全身", "有氧", "柔韧"]

    static func byID(_ id: String) -> Exercise? {
        all.first { $0.id == id }
            ?? LegacyExerciseMap.byOldID[id].flatMap { nid in all.first { $0.id == nid } }
    }

    static func byName(_ name: String) -> Exercise? {
        all.first { $0.name == name }
            ?? LegacyExerciseMap.byOldName[name].flatMap { nid in all.first { $0.id == nid } }
    }

    static func inGroup(_ group: String) -> [Exercise] {
        group == "全部" ? all : all.filter { $0.group == group }
    }

    static func recommended(for profile: UserProfile) -> [Exercise] {
        EvidencePlanner.today(for: profile).items.compactMap { Self.byID($0.exerciseID) }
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
    /// 暂停开始的时刻；nil 表示未暂停
    var pausedAt: Date? = nil
    /// 之前累计的暂停秒数（用于扣减训练时长）
    var pausedTotal: Double? = nil
    var elapsed: TimeInterval = 0
    var setsDone: Int = 0
    var distanceKM: Double = 0
    var kcal: Double = 0
    var avgHR: Int = 0
    var lastHapticAt: Date?
}

extension ActiveSession {
    /// 当前是否暂停中（手机与手表共用同一份快照）
    var isPaused: Bool { pausedAt != nil }

    /// 实际训练秒数：扣除暂停时间；暂停期间冻结在暂停时刻
    func activeSeconds(at now: Date = Date()) -> TimeInterval {
        let end = pausedAt ?? now
        return max(0, end.timeIntervalSince(startedAt) - (pausedTotal ?? 0))
    }

    var elapsedNow: TimeInterval { activeSeconds() }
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

/// 热门分化模板：一键生成一周计划，用户仍可在「我的每周计划」里逐天修改。
/// 模板的容量与频率按 ACSM 2026（每肌群每周 ≥10 组、力量每肌群 ≥2 次）与 Pelland 2026（周容量优先、频率对肌肥大影响小）设计。
enum PlanTemplate: String, CaseIterable, Identifiable {
    case ppl3
    case ppl6
    case chestBackLegs
    case upperLower
    case fullBody

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ppl3: return "推 / 拉 / 腿 · 每周 3 练"
        case .ppl6: return "推 / 拉 / 腿 · 每周 6 练"
        case .chestBackLegs: return "胸 / 背 / 腿 · 三分化"
        case .upperLower: return "上 / 下肢 · 每周 4 练"
        case .fullBody: return "全身 A / B / C · 新手"
        }
    }

    var subtitle: String {
        switch self {
        case .ppl3: return "周一推、周三拉、周五腿；每肌群 1 次/周，单次容量更集中"
        case .ppl6: return "推、拉、腿各两轮 A/B 变式，每肌群 2 次/周，容量更均匀"
        case .chestBackLegs: return "周一胸、周三背、周五腿；经典三分化，每肌群 1 次/周"
        case .upperLower: return "周一/四上肢、周二/五下肢，每肌群 2 次/周"
        case .fullBody: return "每周 3 次全身，每肌群 2–3 次/周，动作少、易恢复"
        }
    }

    var badge: String {
        switch self {
        case .ppl3: return "省时"
        case .ppl6: return "进阶"
        case .chestBackLegs: return "经典"
        case .upperLower: return "均衡"
        case .fullBody: return "新手"
        }
    }

    /// 每个肌群每周被直接训练的次数（模板设计值）
    var frequencyTag: String {
        switch self {
        case .ppl3, .chestBackLegs: return "1 次/周"
        case .ppl6, .upperLower: return "2 次/周"
        case .fullBody: return "2–3 次/周"
        }
    }

    /// 模板对应的循证要点，套用后展示，避免用户只看到动作名而不知道依据
    var evidenceLine: String {
        switch self {
        case .ppl3:
            return "每肌群 1 次/周、单次约 23–24 组：适合每周只能练 3 天的人。增肌看周总容量；想提升力量，优先换成每肌群 2 次的模板。"
        case .ppl6:
            return "A/B 变式把每肌群周容量分到 2 次：多数肌群约 12–20 组/周，进阶者背部可到 20 组出头；复合动作全幅度，组间 90–180 秒。"
        case .chestBackLegs:
            return "每肌群 1 次/周、单次约 22–23 组；单次容量较集中、恢复时间更长。力量目标建议每肌群 ≥2 次。"
        case .upperLower:
            return "每肌群 2 次/周，多数肌群约 10–18 组/周；上下肢分开，力量与增肌兼顾，最贴近 ACSM 2026 的推荐。"
        case .fullBody:
            return "每周 3 次全身，每肌群 2–3 次/周；每个动作 3 组起步，2 周后把主项加到 4 组，逐步达到每肌群每周 ≥10 组。"
        }
    }

    func makeDays() -> [PlanDay] {
        var days = Array(repeating: PlanDay(), count: 7)
        switch self {
        case .ppl3:
            days[0] = Self.day("推 · 胸 / 肩 / 三头", [
                ("平板杠铃卧推", 4, 8), ("上斜哑铃卧推", 4, 10), ("蝴蝶机夹胸", 3, 12),
                ("坐姿哑铃推肩", 4, 8), ("哑铃侧平举", 4, 12), ("绳索下压", 4, 12)
            ])
            days[2] = Self.day("拉 · 背 / 后束 / 二头", [
                ("引体向上", 4, 8), ("高位下拉", 4, 10), ("杠铃划船", 4, 8),
                ("胸托哑铃划船", 3, 12), ("面拉", 4, 15), ("哑铃弯举", 4, 12)
            ])
            days[4] = Self.day("腿 · 股四头 / 腘绳 / 臀", [
                ("杠铃深蹲", 4, 8), ("罗马尼亚硬拉", 4, 10), ("腿举", 4, 12),
                ("坐姿腿弯举", 4, 12), ("杠铃臀推", 4, 10), ("站姿提踵", 4, 15)
            ])
        case .ppl6:
            days[0] = Self.day("推 A · 胸 / 肩 / 三头", [
                ("平板杠铃卧推", 4, 8), ("上斜哑铃卧推", 3, 10), ("坐姿哑铃推肩", 3, 8),
                ("哑铃侧平举", 3, 12), ("绳索下压", 3, 12)
            ])
            days[1] = Self.day("拉 A · 背 / 二头", [
                ("引体向上", 4, 8), ("杠铃划船", 4, 8), ("坐姿绳索划船", 3, 10),
                ("面拉", 3, 15), ("哑铃弯举", 3, 12)
            ])
            days[2] = Self.day("腿 A · 股四头 / 腘绳", [
                ("杠铃深蹲", 4, 8), ("罗马尼亚硬拉", 4, 8), ("腿举", 3, 12),
                ("坐姿腿弯举", 3, 12), ("站姿提踵", 4, 15)
            ])
            days[3] = Self.day("推 B · 上胸 / 肩 / 三头", [
                ("上斜杠铃卧推", 4, 8), ("器械推胸", 3, 10), ("器械推肩", 3, 10),
                ("单臂绳索侧平举", 3, 12), ("过顶绳索臂屈伸", 3, 12), ("蝴蝶机夹胸", 2, 15)
            ])
            days[4] = Self.day("拉 B · 背阔 / 后束 / 二头", [
                ("高位下拉", 4, 10), ("单臂哑铃划船", 3, 10), ("胸托T杠划船", 3, 12),
                ("反向蝴蝶机", 3, 15), ("锤式弯举", 3, 12), ("直臂下压", 2, 15)
            ])
            days[5] = Self.day("腿 B · 臀腿 / 小腿", [
                ("哈克深蹲", 4, 10), ("保加利亚分腿蹲", 3, 10), ("俯卧腿弯举", 3, 12),
                ("腿屈伸", 3, 15), ("杠铃臀推", 3, 10), ("坐姿提踵", 3, 15)
            ])
        case .chestBackLegs:
            days[0] = Self.day("胸日 · 胸 / 三头", [
                ("平板杠铃卧推", 4, 8), ("上斜杠铃卧推", 4, 10), ("器械推胸", 3, 10),
                ("哑铃飞鸟", 4, 12), ("双杠臂屈伸", 3, 10), ("绳索下压", 4, 12)
            ])
            days[2] = Self.day("背日 · 背 / 二头", [
                ("引体向上", 4, 8), ("杠铃划船", 4, 8), ("高位下拉", 4, 10),
                ("胸托T杠划船", 3, 12), ("直臂下压", 3, 15), ("哑铃弯举", 4, 12)
            ])
            days[4] = Self.day("腿日 · 腿 / 臀 / 小腿", [
                ("杠铃深蹲", 4, 8), ("罗马尼亚硬拉", 4, 10), ("腿举", 4, 12),
                ("坐姿腿弯举", 4, 12), ("杠铃臀推", 3, 10), ("站姿提踵", 4, 15)
            ])
        case .upperLower:
            days[0] = Self.day("上肢 A · 胸 / 背 / 肩", [
                ("平板杠铃卧推", 4, 8), ("杠铃划船", 4, 8), ("坐姿哑铃推肩", 3, 10),
                ("高位下拉", 3, 10), ("哑铃侧平举", 3, 12), ("绳索下压", 3, 12),
                ("哑铃弯举", 3, 12)
            ])
            days[1] = Self.day("下肢 A · 股四头 / 腘绳 / 核心", [
                ("杠铃深蹲", 4, 8), ("罗马尼亚硬拉", 4, 10), ("腿举", 3, 12),
                ("坐姿腿弯举", 3, 12), ("站姿提踵", 4, 15), ("健腹轮", 3, 10)
            ])
            days[3] = Self.day("上肢 B · 上胸 / 背 / 肩", [
                ("上斜哑铃卧推", 4, 10), ("单臂哑铃划船", 4, 10), ("器械推肩", 3, 10),
                ("胸托T杠划船", 3, 12), ("面拉", 3, 15), ("过顶绳索臂屈伸", 3, 12),
                ("锤式弯举", 3, 12)
            ])
            days[4] = Self.day("下肢 B · 臀腿 / 核心", [
                ("哈克深蹲", 4, 10), ("保加利亚分腿蹲", 3, 10), ("杠铃臀推", 4, 10),
                ("俯卧腿弯举", 3, 12), ("腿屈伸", 3, 15), ("坐姿提踵", 3, 15),
                ("悬垂举腿", 3, 10)
            ])
        case .fullBody:
            days[0] = Self.day("全身 A · 腿 / 胸 / 背", [
                ("杠铃深蹲", 3, 8), ("平板杠铃卧推", 3, 8), ("坐姿绳索划船", 3, 10),
                ("哑铃推肩", 3, 10), ("绳索下压", 3, 12), ("卷腹", 3, 15)
            ])
            days[2] = Self.day("全身 B · 腿 / 背 / 胸 / 核心", [
                ("罗马尼亚硬拉", 3, 10), ("高位下拉", 3, 10), ("上斜哑铃卧推", 3, 10),
                ("腿举", 3, 12), ("哑铃弯举", 3, 12), ("死虫", 3, 12)
            ])
            days[4] = Self.day("全身 C · 腿 / 臀 / 肩 / 背", [
                ("高脚杯深蹲", 3, 12), ("器械推胸", 3, 10), ("单臂哑铃划船", 3, 10),
                ("哑铃侧平举", 3, 12), ("杠铃臀推", 3, 10), ("悬垂举腿", 3, 10)
            ])
        }
        return days
    }

    private static func day(_ title: String, _ rows: [(String, Int, Int)]) -> PlanDay {
        let items = rows.compactMap { name, sets, reps -> PlanItem? in
            guard let ex = ExerciseLibrary.byName(name) else { return nil }
            return PlanItem(exerciseID: ex.id, sets: sets, reps: reps)
        }
        return PlanDay(title: title, items: items)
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
