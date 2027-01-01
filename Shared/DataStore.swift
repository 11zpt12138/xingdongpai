import Foundation
import Combine

let XDDataDidChange = Notification.Name("XDDataDidChange")

final class DataStore: ObservableObject {
    @Published var profile: UserProfile = UserProfile()
    @Published var sets: [WorkoutSet] = []
    @Published var cardio: [CardioRecord] = []
    @Published var active: ActiveSession?
    @Published var isPro: Bool = false
    /// 吸气瞬间手表是否震动（默认开启；关掉后呼吸节拍与计时照常，只是静默）
    @Published var hapticOn: Bool = true
    /// 自定义每周训练计划（手机与手表共用）
    @Published var myPlan: MyPlan = MyPlan()
    /// 未解锁专业版时的试用起点
    @Published var trialStart: Date?
    /// 训练结束后待展示「拉伸放松」提醒（只在本机生效，不随快照同步）
    @Published var stretchPending = false
    /// 组间恢复良好时自动加一组（本机设置项，不同步到手表）
    @Published var autoAddOn: Bool = true

    /// 本次训练已夸奖过的重量（同一动作只有重量继续增加才再次夸奖）
    private var praisedWeights: [String: Double] = [:]

    private let defaults = UserDefaults.standard
    private let snapshotKey = "xingdongpai.snapshot.v1"
    private let trialKey = "xingdongpai.trialStart"
    private var lastApplied: Date = .distantPast
    private var applying = false

    /// App Store 正式版免费试用 2 天；TestFlight / 开发版（我方测试版本）试用 30 天
    static let productionTrialDays = 2
    static let sandboxTrialDays = 30

    /// 当前生效的试用天数（手机通过同步下发，避免手表端判断不一致）
    private(set) var trialDays: Int

    private static var detectedTrialDays: Int {
        // 正式版收据文件名为 receipt；TestFlight / 沙盒 / 模拟器为 sandboxReceipt 或没有收据
        if let url = Bundle.main.appStoreReceiptURL, url.lastPathComponent == "receipt" {
            return productionTrialDays
        }
        return sandboxTrialDays
    }

    init() {
        trialDays = Self.detectedTrialDays
        load()
        ensureTrial()
        seedShotDemoIfNeeded()
    }

    /// 仅 CI 截图用（以 `-shot` 启动且本机没有任何记录时）：填入一份演示数据，
    /// 让「记录」页的日历、热量与最近记录不是空的。正常启动不会触发。
    private func seedShotDemoIfNeeded() {
        guard ProcessInfo.processInfo.arguments.contains("-shot"),
              sets.isEmpty, cardio.isEmpty else { return }
        let cal = Calendar.current
        let now = Date()
        let ids = ["bench", "e003", "pulldown", "row", "e010", "e006"]
        var made: [WorkoutSet] = []
        for week in stride(from: 7, through: 0, by: -1) {
            for dayOffset in [0, 2, 4] {
                guard let base = cal.date(byAdding: .day, value: -(week * 7 + dayOffset), to: now) else { continue }
                let evening = cal.date(bySettingHour: 19, minute: 10, second: 0, of: base) ?? base
                let stamp = evening > now ? now.addingTimeInterval(-3600) : evening
                guard stamp <= now else { continue }
                for (k, id) in ids.enumerated() {
                    let reps = 8 + ((week + k) % 3) * 2
                    let weight = 40.0 + Double(k * 10 + (7 - week) * 2)
                    let met = ExerciseLibrary.byID(id)?.met ?? 5
                    let kcal = met * weight * 0.0175 * 6
                    made.append(WorkoutSet(exerciseID: id, reps: reps, weight: weight, kcal: kcal, date: stamp))
                }
            }
        }
        sets = made
        for week in stride(from: 6, through: 0, by: -2) {
            for d in [1, 3, 5] {
                guard let base = cal.date(byAdding: .day, value: -(week * 7 + d), to: now), base <= now else { continue }
                let stamp = cal.date(bySettingHour: 7, minute: 20, second: 0, of: base) ?? base
                cardio.append(CardioRecord(kind: "跑步", seconds: 1800 + d * 120,
                                           distanceKM: 4.6 + Double(d) * 0.3, kcal: 300.0 + Double(d) * 20,
                                           avgHR: 146 + d, date: stamp))
            }
        }
        save()
    }

    // MARK: - 专业版试用（正式版 2 天 / TestFlight 测试版 30 天）

    var trialEnd: Date? {
        trialStart.map { $0.addingTimeInterval(Double(trialDays) * 24 * 60 * 60) }
    }

    /// 未购买且仍在试用期内
    var trialActive: Bool {
        guard !isPro, let end = trialEnd else { return false }
        return Date() < end
    }

    /// 试用到期且未购买：专业版功能锁定
    var trialExpired: Bool {
        !isPro && !trialActive
    }

    /// 是否可完整使用专业版功能（已购买或试用中）
    var hasFullAccess: Bool {
        isPro || trialActive
    }

    /// 试用到期且未购买：进入只读模式（可查看历史 / 动作库 / 统计与年度日历，不能开始新训练或新增、修改记录）
    var isReadOnly: Bool {
        trialExpired
    }

    /// 今日计划：启用「我的每周计划」且今天有动作时用用户自己的计划，否则按阶段 × BMI 推荐
    var todayPlan: DailyPlan {
        EvidencePlanner.today(for: profile, myPlan: myPlan)
    }

    /// 试用剩余小时数（向上取整，至少 0）
    var trialHoursLeft: Int {
        guard !isPro, let end = trialEnd else { return 0 }
        return max(0, Int(ceil(end.timeIntervalSinceNow / 3600.0)))
    }

    /// 剩余时间文案：如「1 天 23 小时」/「5 小时」
    var trialLeftText: String {
        let h = trialHoursLeft
        if h >= 24 { return "\(h / 24) 天 \(h % 24) 小时" }
        return "\(h) 小时"
    }

    /// App 回到前台时调用，刷新试用状态（触发界面重算）
    func refreshTrial() {
        objectWillChange.send()
    }

    private func ensureTrial() {
        if trialStart == nil {
            let now = Date()
            trialStart = now
            defaults.set(now.timeIntervalSince1970, forKey: trialKey)
        }
    }

    // MARK: - 持久化

    func snapshot() -> SyncPayload {
        SyncPayload(profile: profile, sets: sets, cardio: cardio, active: active, isPro: isPro,
                    hapticOn: hapticOn, myPlan: myPlan, trialStart: trialStart,
                    trialDays: trialDays, updatedAt: Date())
    }

    private func load() {
        // 先读本地试用起点，旧存档没有该字段时沿用本地值
        if let ts = defaults.object(forKey: trialKey) as? Double {
            trialStart = Date(timeIntervalSince1970: ts)
        }
        guard let data = defaults.data(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(SyncPayload.self, from: data) else {
            isPro = defaults.bool(forKey: "xingdongpai.pro")
            hapticOn = defaults.object(forKey: "xingdongpai.hapticOn") as? Bool ?? true
            autoAddOn = defaults.object(forKey: "xingdongpai.autoAddOn") as? Bool ?? true
            if let planData = defaults.data(forKey: "xingdongpai.myPlan"),
               let plan = try? JSONDecoder().decode(MyPlan.self, from: planData) {
                myPlan = plan
            }
            return
        }
        applying = true
        profile = decoded.profile
        sets = decoded.sets
        cardio = decoded.cardio
        active = decoded.active
        isPro = decoded.isPro || defaults.bool(forKey: "xingdongpai.pro")
        hapticOn = decoded.hapticOn ?? (defaults.object(forKey: "xingdongpai.hapticOn") as? Bool ?? true)
        autoAddOn = defaults.object(forKey: "xingdongpai.autoAddOn") as? Bool ?? true
        if let plan = decoded.myPlan {
            myPlan = plan
        } else if let planData = defaults.data(forKey: "xingdongpai.myPlan"),
                  let plan = try? JSONDecoder().decode(MyPlan.self, from: planData) {
            myPlan = plan
        }
        if let ts = decoded.trialStart {
            trialStart = ts
        }
        if let d = decoded.trialDays {
            trialDays = d
        }
        lastApplied = decoded.updatedAt
        applying = false
    }

    private func persist(_ payload: SyncPayload) {
        if let data = try? JSONEncoder().encode(payload) {
            defaults.set(data, forKey: snapshotKey)
        }
        defaults.set(isPro, forKey: "xingdongpai.pro")
        defaults.set(hapticOn, forKey: "xingdongpai.hapticOn")
        defaults.set(autoAddOn, forKey: "xingdongpai.autoAddOn")
        if let ts = trialStart {
            defaults.set(ts.timeIntervalSince1970, forKey: trialKey)
        }
        if let planData = try? JSONEncoder().encode(myPlan) {
            defaults.set(planData, forKey: "xingdongpai.myPlan")
        }
    }

    /// 本地修改后调用：写盘 + 通知 WatchSync 发给另一台设备。
    func save() {
        let payload = snapshot()
        lastApplied = payload.updatedAt
        persist(payload)
        guard !applying else { return }
        NotificationCenter.default.post(name: XDDataDidChange, object: payload)
    }

    /// 收到另一台设备的快照时调用：只落盘，不再广播，避免 ping-pong。返回是否应用成功（旧快照被忽略）
    @discardableResult
    func apply(_ payload: SyncPayload) -> Bool {
        guard payload.updatedAt > lastApplied else { return false }
        applying = true
        profile = payload.profile
        sets = payload.sets
        cardio = payload.cardio
        active = payload.active
        isPro = payload.isPro
        hapticOn = payload.hapticOn ?? hapticOn
        if let plan = payload.myPlan { myPlan = plan }
        if let ts = payload.trialStart { trialStart = ts }
        if let d = payload.trialDays { trialDays = d }
        lastApplied = payload.updatedAt
        persist(payload)
        applying = false
        return true
    }

    // MARK: - 业务动作

    func updateProfile(_ new: UserProfile) {
        profile = new
        save()
    }

    func setPro(_ value: Bool) {
        isPro = value
        save()
    }

    /// 切换「吸气震动」开关：轻量写盘并同步到另一台设备，不动训练数据。
    func setHaptic(_ on: Bool) {
        hapticOn = on
        save()
    }

    func toggleHaptic() {
        setHaptic(!hapticOn)
    }

    /// 「恢复良好自动加组」开关
    func setAutoAdd(_ on: Bool) {
        autoAddOn = on
        defaults.set(on, forKey: "xingdongpai.autoAddOn")
    }

    /// 撤销最近记录的一组（自动加组后可一键回退，不污染训练记录）
    @discardableResult
    func removeLastSet(exerciseID: String) -> Bool {
        guard hasFullAccess else { return false }
        guard let idx = sets.lastIndex(where: { $0.exerciseID == exerciseID }) else { return false }
        let removed = sets.remove(at: idx)
        if var a = active, a.mode == "strength" {
            a.setsDone = max(0, a.setsDone - 1)
            a.kcal = max(0, a.kcal - removed.kcal)
            active = a
        }
        save()
        return true
    }

    /// 保存整份每周计划（含启停），写盘并同步到手表
    func savePlan(_ plan: MyPlan) {
        myPlan = plan
        save()
    }

    /// 只切换计划启用状态，保留已保存内容
    func setPlanOn(_ on: Bool) {
        myPlan.on = on
        save()
    }

    func startStrength(exerciseID: String) {
        // 只读模式（试用到期且未解锁）：不允许开始新的训练
        guard hasFullAccess else { return }
        // 同一次力量训练内切换动作：保留已做组数、热量与开始时间；超过 6 小时或跨天视为新训练
        if var s = active, s.mode == "strength",
           Calendar.current.isDateInToday(s.startedAt),
           Date().timeIntervalSince(s.startedAt) < 6 * 3600 {
            s.exerciseID = exerciseID
            s.cardioKind = nil
            active = s
        } else {
            active = ActiveSession(mode: "strength", exerciseID: exerciseID, startedAt: Date())
            praisedWeights = [:]
        }
        save()
    }

    /// 手表控制页「新训练」：结束当前会话后强制开始一次全新的力量训练（重新计时）
    func startNewStrength(exerciseID: String) {
        guard hasFullAccess else { return }
        active = ActiveSession(mode: "strength", exerciseID: exerciseID, startedAt: Date())
        praisedWeights = [:]
        save()
    }

    /// 记录一组力量训练；若重量超过同性别同体重平均水平，返回夸奖 + 安全提醒（同一动作只在重量继续增加时再次触发）
    @discardableResult
    func addSet(exerciseID: String, reps: Int, weight: Double) -> LiftPraise? {
        // 只读模式：不允许新增或修改训练记录
        guard hasFullAccess else { return nil }
        let ex = ExerciseLibrary.byID(exerciseID)
        let kcal = ex.map { $0.met * weight * 0.0175 * 60 } ?? 0
        sets.append(WorkoutSet(exerciseID: exerciseID, reps: reps, weight: weight, kcal: kcal))
        // 显式取出再写回，确保 @Published 一定发布更新（可选链原地修改在部分场景不会刷新界面）
        if var a = active, a.mode == "strength" {
            a.setsDone += 1
            a.kcal += kcal
            a.exerciseID = exerciseID
            active = a
        }
        var praise: LiftPraise?
        if let ex, weight > (praisedWeights[exerciseID] ?? 0),
           let p = StrengthStandards.praise(for: ex, weight: weight, reps: reps, profile: profile) {
            praise = p
            praisedWeights[exerciseID] = weight
        }
        save()
        return praise
    }

    func startCardio(kind: String) {
        // 只读模式：不允许开始新的有氧训练
        guard hasFullAccess else { return }
        active = ActiveSession(mode: "cardio", cardioKind: kind, startedAt: Date())
        save()
    }

    func updateCardio(distanceKM: Double, kcal: Double, avgHR: Int) {
        guard hasFullAccess else { return }
        guard var a = active, a.mode == "cardio" else { return }
        a.distanceKM = distanceKM
        a.kcal = kcal
        if avgHR > 0 { a.avgHR = avgHR }
        active = a
        save()
    }

    @discardableResult
    func finishCardio() -> CardioRecord? {
        guard let a = active, a.mode == "cardio" else { return nil }
        // 只读模式：不新增记录，仅收起进行中的会话
        guard hasFullAccess else {
            active = nil
            save()
            return nil
        }
        let rec = CardioRecord(kind: a.cardioKind ?? "跑步",
                               seconds: Int(a.activeSeconds()),
                               distanceKM: a.distanceKM,
                               kcal: a.kcal,
                               avgHR: a.avgHR)
        cardio.append(rec)
        active = nil
        stretchPending = true
        praisedWeights = [:]
        save()
        return rec
    }

    func finishSession() {
        guard active != nil else { return }
        active = nil
        stretchPending = true
        praisedWeights = [:]
        save()
    }

    /// 展示过拉伸提醒后调用
    func consumeStretchReminder() {
        stretchPending = false
    }

    // MARK: - 暂停 / 继续（手机与手表同步同一份状态）

    /// 暂停当前训练：训练计时与手表端实时采集都会冻结
    func pauseSession() {
        guard hasFullAccess else { return }
        guard var a = active, a.pausedAt == nil else { return }
        a.pausedAt = Date()
        active = a
        save()
    }

    /// 继续当前训练：把本次暂停时长累计进 pausedTotal 后恢复计时
    func resumeSession() {
        guard hasFullAccess else { return }
        guard var a = active, let p = a.pausedAt else { return }
        a.pausedTotal = (a.pausedTotal ?? 0) + max(0, Date().timeIntervalSince(p))
        a.pausedAt = nil
        active = a
        save()
    }

    func togglePause() {
        if active?.isPaused == true { resumeSession() } else { pauseSession() }
    }

    func resetAll() {
        profile = UserProfile()
        sets = []
        cardio = []
        active = nil
        save()
    }
}
