import Foundation
import HealthKit
import Combine

final class HealthKitManager: NSObject, ObservableObject {
    @Published var heartRate: Int = 0
    @Published var activeEnergy: Double = 0
    @Published var distanceKM: Double = 0
    @Published var authorized = false
    /// 超限心率弹窗（非 nil 时页面弹出提醒；连续震动由脉冲定时器驱动）
    @Published var hrAlert: HRAlert?

    /// 最近约 3 分钟的心率采样（组间恢复判定用；同一秒只留一条）
    @Published private(set) var hrTrace: [(date: Date, bpm: Int)] = []
    /// 最近一条心率变异性 SDNN（毫秒）；手表没写库时为 nil
    @Published private(set) var hrvSDNN: Double?

    private let health = HKHealthStore()
    private var hrQuery: HKAnchoredObjectQuery?
    private var hrvQuery: HKAnchoredObjectQuery?
    private var anchor: HKQueryAnchor?
    private var hrvAnchor: HKQueryAnchor?

    private var profile = UserProfile()
    private var currentActive: ActiveSession?
    private var lastAlertAt: Date?
    private var mutedUntil: Date?
    private var pulseTimer: Timer?

    override init() {
        super.init()
    }

    var maxHeartRate: Int {
        HeartRateSafety(profile: profile).maxHR
    }

    /// 兼容旧调用：只更新年龄
    func configure(age: Int) {
        profile.age = age
    }

    /// 按完整资料（性别 / 年龄 / 体重 / 阶段）个性化心率安全区间
    func configure(profile: UserProfile) {
        self.profile = profile
        DispatchQueue.main.async { [weak self] in
            guard let self, let a = self.currentActive, !a.isPaused, self.heartRate > 0 else { return }
            self.evaluateOnMain(self.heartRate)
        }
    }

    /// 当前训练状态（用于判断是否监测、力量 / 有氧与暂停）
    func updateActive(_ a: ActiveSession?) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.currentActive = a
            if a == nil || a?.isPaused == true {
                self.clearAlert(resetMute: a == nil)
            } else if self.heartRate > 0 {
                self.evaluateOnMain(self.heartRate)
            }
        }
    }

    func hrZone() -> Int {
        guard heartRate > 0 else { return 0 }
        let ratio = Double(heartRate) / max(1, Double(maxHeartRate))
        switch ratio {
        case ..<0.5: return 1
        case ..<0.6: return 2
        case ..<0.7: return 3
        case ..<0.85: return 4
        default: return 5
        }
    }

    func authorize() {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let read: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!,
            HKObjectType.quantityType(forIdentifier: .distanceCycling)!,
            HKObjectType.workoutType()
        ]
        let write: Set<HKSampleType> = [
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!,
            HKObjectType.quantityType(forIdentifier: .distanceCycling)!,
            HKObjectType.workoutType()
        ]
        health.requestAuthorization(toShare: write, read: read) { [weak self] ok, _ in
            DispatchQueue.main.async {
                self?.authorized = ok
                if ok {
                    self?.startHeartRate()
                    self?.startHRV()
                    self?.refreshTodayTotals()
                    #if os(watchOS)
                    // 授权完成前如果已经进入训练，补启动实时心率采集
                    self?.startLiveWorkout()
                    #endif
                }
            }
        }
    }

    /// 收到 Apple Watch 实时心率时调用（训练中以手表读数为准）
    func applyWatchHeartRate(_ bpm: Int) {
        guard bpm > 30, bpm < 240 else { return }
        if heartRate != bpm { heartRate = bpm }
        noteHeartRate(bpm)
        evaluateHeartRate(bpm)
    }

    /// 记一条心率采样（同一秒只留一条，最多保留 180 条 ≈ 3 分钟）
    private func noteHeartRate(_ bpm: Int, at date: Date = Date()) {
        guard bpm > 30, bpm < 240 else { return }
        if let last = hrTrace.last, date.timeIntervalSince(last.date) < 1 { return }
        hrTrace.append((date: date, bpm: bpm))
        if hrTrace.count > 180 { hrTrace.removeFirst(hrTrace.count - 180) }
    }

    // MARK: - 实时心率（HealthKit 读数）

    func startHeartRate() {
        guard hrQuery == nil else { return }
        let type = HKQuantityType.quantityType(forIdentifier: .heartRate)!
        let query = HKAnchoredObjectQuery(type: type,
                                          predicate: nil,
                                          anchor: anchor,
                                          limit: HKObjectQueryNoLimit) { [weak self] _, samples, _, newAnchor, _ in
            self?.handleHeartSamples(samples)
            self?.anchor = newAnchor
        }
        query.updateHandler = { [weak self] _, samples, _, newAnchor, _ in
            self?.handleHeartSamples(samples)
            self?.anchor = newAnchor
        }
        health.execute(query)
        hrQuery = query
    }

    private func handleHeartSamples(_ samples: [HKSample]?) {
        guard let sample = samples?.compactMap({ $0 as? HKQuantitySample }).last else { return }
        let bpm = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        let value = Int(bpm.rounded())
        DispatchQueue.main.async {
            self.heartRate = value
            self.noteHeartRate(value, at: sample.endDate)
            self.evaluateHeartRate(value)
        }
    }

    // MARK: - 心率变异性（组间恢复判定用；拿不到不影响其它功能）

    func startHRV() {
        guard hrvQuery == nil, HKHealthStore.isHealthDataAvailable(),
              let type = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }
        let query = HKAnchoredObjectQuery(type: type,
                                         predicate: nil,
                                         anchor: hrvAnchor,
                                         limit: HKObjectQueryNoLimit) { [weak self] _, samples, _, newAnchor, _ in
            self?.handleHRVSamples(samples)
            self?.hrvAnchor = newAnchor
        }
        query.updateHandler = { [weak self] _, samples, _, newAnchor, _ in
            self?.handleHRVSamples(samples)
            self?.hrvAnchor = newAnchor
        }
        health.execute(query)
        hrvQuery = query
    }

    private func handleHRVSamples(_ samples: [HKSample]?) {
        guard let sample = samples?.compactMap({ $0 as? HKQuantitySample }).last else { return }
        let ms = sample.quantity.doubleValue(for: HKUnit.secondUnit(with: .milli))
        guard ms > 0, ms < 2000 else { return }
        DispatchQueue.main.async { self.hrvSDNN = ms }
    }

    #if targetEnvironment(simulator)
    // MARK: - 仅模拟器自动化（启动参数 -simHeartRate）
    // 合成一条「运动高心率 → 休息回落」曲线，让组间恢复自动加组在没有手表的模拟器上也能跑通；
    // 正常启动（无该参数）与真机完全不生效。

    private var simHRTimer: Timer?
    private var simRestStart: Date?
    private var simActive = false

    func startSimulatedHeartRateIfNeeded() {
        guard ProcessInfo.processInfo.arguments.contains("-simHeartRate"), simHRTimer == nil else { return }
        simActive = true
        simulateRestEnded()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.stepSimulatedHeartRate() }
        simHRTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    /// 休息窗口开始：心率从运动峰值 152 以 1.1 bpm/秒回落，最低 112
    func simulateRestStarted() {
        guard simActive else { return }
        simRestStart = Date()
    }

    /// 休息结束 / 开始下一组：回到运动峰值
    func simulateRestEnded() {
        guard simActive else { return }
        simRestStart = nil
        pushSimulatedHeartRate(152)
    }

    private func stepSimulatedHeartRate() {
        guard simActive else { return }
        let bpm: Int
        if let start = simRestStart {
            let elapsed = Date().timeIntervalSince(start)
            bpm = max(112, Int((152.0 - elapsed * 1.1).rounded()))
        } else {
            bpm = 152 + Int.random(in: -2...2)
        }
        pushSimulatedHeartRate(bpm)
    }

    private func pushSimulatedHeartRate(_ bpm: Int) {
        if heartRate != bpm { heartRate = bpm }
        noteHeartRate(bpm)
    }
    #endif

    // MARK: - 心率安全监测（按年龄 / 性别 / BMI / 阶段 / 运动类型）

    private func evaluateHeartRate(_ bpm: Int) {
        dispatchToMain { self.evaluateOnMain(bpm) }
    }

    private func dispatchToMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    private func evaluateOnMain(_ bpm: Int) {
        guard bpm > 30, bpm < 240 else { return }
        guard let a = currentActive, !a.isPaused else {
            clearAlert(resetMute: true)
            return
        }
        let range = HeartRateSafety(profile: profile).bounds(for: a)
        // 回落到上限以下 5 bpm 视为恢复，结束提醒
        if bpm < range.warningHigh - 5 {
            if hrAlert != nil { clearAlert(resetMute: true) }
            return
        }
        guard bpm >= range.warningHigh else { return }
        if let muted = mutedUntil, Date() < muted { return }

        let now = Date()
        let exercise = a.mode == "cardio"
            ? (a.cardioKind ?? "有氧")
            : (a.exerciseID.flatMap { ExerciseLibrary.byID($0)?.name } ?? "力量训练")
        let isNew = hrAlert == nil
        let elapsed = lastAlertAt.map { now.timeIntervalSince($0) } ?? .infinity
        if isNew || elapsed > 8 {
            lastAlertAt = now
            hrAlert = HRAlert(bpm: bpm, range: range, exercise: exercise, date: now)
        }
        startPulseIfNeeded()
    }

    /// 连续震动：弹窗未确认期间每 1.8 秒一次，直到心率回落或用户点「我知道了」
    private func startPulseIfNeeded() {
        guard pulseTimer == nil else { return }
        let timer = Timer(timeInterval: 1.8, repeats: true) { [weak self] _ in
            guard let self else { return }
            guard self.hrAlert != nil, self.currentActive != nil else {
                self.stopPulse()
                return
            }
            Haptics.heartAlertPulse()
        }
        pulseTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopPulse() {
        pulseTimer?.invalidate()
        pulseTimer = nil
    }

    /// 用户点「我知道了」：本次提醒静音 60 秒；若心率持续超限，60 秒后会再次提醒
    func acknowledgeHRAlert() {
        dispatchToMain {
            self.hrAlert = nil
            self.stopPulse()
            self.mutedUntil = Date().addingTimeInterval(60)
        }
    }

    private func clearAlert(resetMute: Bool) {
        if hrAlert != nil { hrAlert = nil }
        stopPulse()
        if resetMute { mutedUntil = nil }
    }

    // MARK: - 手表端实时心率采集（训练期间）

    #if os(watchOS)
    private var workoutSession: HKWorkoutSession?
    private var liveBuilder: HKLiveWorkoutBuilder?
    private var wantLiveWorkout = false
    /// 当前快照是否为暂停状态（同步到手表后让 HKWorkoutSession 暂停 / 恢复）
    private var wantPaused = false
    private var liveMode = "strength"
    private var liveCardioKind: String?
    private var lastSentHR = 0

    /// 训练开始时传入当前 session；结束时传 nil。
    /// 只有手表端运行真实 HKWorkoutSession，才能拿到实时心率并同步给 iPhone。
    /// 力量训练使用「传统力量训练」模式，有氧按项目选择跑步 / 步行 / 单车 / 划船模式。
    func setLiveWorkout(active: ActiveSession?) {
        guard let active else {
            wantLiveWorkout = false
            wantPaused = false
            stopLiveWorkout()
            return
        }
        let same = wantLiveWorkout && workoutSession != nil
            && liveMode == active.mode && liveCardioKind == active.cardioKind
        liveMode = active.mode
        liveCardioKind = active.cardioKind
        wantLiveWorkout = true
        wantPaused = active.isPaused
        if same {
            applyPauseState()
            return
        }
        if workoutSession != nil { stopLiveWorkout() }
        if authorized { startLiveWorkout() }
    }

    /// 把 wantPaused 应用到当前 HKWorkoutSession
    private func applyPauseState() {
        guard let session = workoutSession else { return }
        if wantPaused {
            if session.state == .running { session.pause() }
        } else {
            if session.state == .paused { session.resume() }
        }
    }

    private func startLiveWorkout() {
        guard wantLiveWorkout, authorized, workoutSession == nil, HKHealthStore.isHealthDataAvailable() else { return }
        let config = HKWorkoutConfiguration()
        if liveMode == "cardio" {
            switch liveCardioKind ?? "跑步" {
            case "跑步": config.activityType = .running
            case "爬坡走": config.activityType = .walking
            case "单车": config.activityType = .cycling
            case "划船机": config.activityType = .rowing
            default: config.activityType = .other
            }
            config.locationType = .indoor
        } else {
            config.activityType = .traditionalStrengthTraining
            config.locationType = .indoor
        }
        do {
            let session = try HKWorkoutSession(healthStore: health, configuration: config)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: health, workoutConfiguration: config)
            session.delegate = self
            builder.delegate = self
            workoutSession = session
            liveBuilder = builder
            lastSentHR = 0
            session.startActivity(with: Date())
            builder.beginCollection(withStart: Date()) { _, _ in }
            // 若开始时就处于暂停状态，等 session 进入 running 后由 delegate 立即暂停
            if wantPaused { applyPauseState() }
        } catch {
            workoutSession = nil
            liveBuilder = nil
        }
    }

    private func stopLiveWorkout() {
        guard let session = workoutSession else { return }
        workoutSession = nil
        let builder = liveBuilder
        liveBuilder = nil
        lastSentHR = 0
        session.end()
        builder?.endCollection(withEnd: Date()) { _, _ in
            // 训练记录由 iPhone 统一写入健康 App，手表端只采实时心率，丢弃这份副本避免重复
            builder?.discardWorkout()
        }
    }
    #endif

    // MARK: - 当日累计

    func refreshTodayTotals() {
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)

        let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
        let eQuery = HKStatisticsQuery(quantityType: energyType,
                                       quantitySamplePredicate: predicate,
                                       options: .cumulativeSum) { [weak self] _, stats, _ in
            let value = stats?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
            DispatchQueue.main.async { self?.activeEnergy = value }
        }
        health.execute(eQuery)

        let distanceType = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning)!
        let dQuery = HKStatisticsQuery(quantityType: distanceType,
                                       quantitySamplePredicate: predicate,
                                       options: .cumulativeSum) { [weak self] _, stats, _ in
            let meters = stats?.sumQuantity()?.doubleValue(for: .meter()) ?? 0
            DispatchQueue.main.async { self?.distanceKM = meters / 1000 }
        }
        health.execute(dQuery)
    }

    // MARK: - 训练结束写入 Apple 健康

    /// 把一次完整训练写入「健康」App：体能训练（对应运动类型）+ 活跃能量 + 距离（有氧）
    /// 力量训练用「传统力量训练」；有氧按项目映射跑步 / 步行 / 单车 / 划船。
    func saveWorkout(session a: ActiveSession, endedAt end: Date = Date()) {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let start = a.startedAt
        let duration = a.activeSeconds(at: end)
        guard duration >= 20 else { return }
        let config = HKWorkoutConfiguration()
        var distanceType: HKQuantityTypeIdentifier?
        if a.mode == "cardio" {
            switch a.cardioKind ?? "跑步" {
            case "跑步":
                config.activityType = .running
                distanceType = .distanceWalkingRunning
            case "爬坡走":
                config.activityType = .walking
                distanceType = .distanceWalkingRunning
            case "单车":
                config.activityType = .cycling
                distanceType = .distanceCycling
            case "划船机":
                config.activityType = .rowing
                distanceType = nil
            default:
                config.activityType = .other
            }
            config.locationType = .indoor
        } else {
            config.activityType = .traditionalStrengthTraining
            config.locationType = .indoor
        }

        let builder = HKWorkoutBuilder(healthStore: health, configuration: config, device: .local())
        builder.beginCollection(withStart: start) { [weak self] success, _ in
            guard success else { return }
            var samples: [HKSample] = []
            if a.kcal > 0, let type = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) {
                let q = HKQuantity(unit: .kilocalorie(), doubleValue: a.kcal)
                samples.append(HKQuantitySample(type: type, quantity: q, start: start, end: end))
            }
            if a.mode == "cardio", a.distanceKM > 0,
               let id = distanceType, let type = HKObjectType.quantityType(forIdentifier: id) {
                let q = HKQuantity(unit: .meter(), doubleValue: a.distanceKM * 1000)
                samples.append(HKQuantitySample(type: type, quantity: q, start: start, end: end))
            }
            builder.add(samples) { _, _ in
                builder.endCollection(withEnd: end) { _, _ in
                    builder.finishWorkout { _, _ in
                        DispatchQueue.main.async { self?.refreshTodayTotals() }
                    }
                }
            }
        }
    }
}

#if os(watchOS)
extension HealthKitManager: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                        from fromState: HKWorkoutSessionState, date: Date) {
        DispatchQueue.main.async {
            if toState == .running {
                // session 真正进入 running 后，如快照是暂停状态则立即暂停
                if self.workoutSession === workoutSession && self.wantPaused && workoutSession.state == .running {
                    workoutSession.pause()
                }
                return
            }
            if toState == .paused { return }
            guard toState == .ended || toState == .stopped else { return }
            if self.workoutSession === workoutSession {
                self.workoutSession = nil
                let builder = self.liveBuilder
                self.liveBuilder = nil
                builder?.endCollection(withEnd: Date()) { _, _ in builder?.discardWorkout() }
            }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {}

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        guard let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate),
              collectedTypes.contains(hrType),
              let stats = workoutBuilder.statistics(for: hrType) else { return }
        guard let quantity = stats.mostRecentQuantity() ?? stats.averageQuantity() else { return }
        let bpm = Int(quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute())).rounded())
        guard bpm > 30, bpm < 240 else { return }
        DispatchQueue.main.async {
            if self.heartRate != bpm { self.heartRate = bpm }
            self.evaluateHeartRate(bpm)
            if bpm != self.lastSentHR {
                self.lastSentHR = bpm
                WatchSync.shared.sendHeartRate(bpm)
            }
        }
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
#endif
