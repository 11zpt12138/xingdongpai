import Foundation
import HealthKit
import Combine

final class HealthKitManager: NSObject, ObservableObject {
    @Published var heartRate: Int = 0
    @Published var activeEnergy: Double = 0
    @Published var distanceKM: Double = 0
    @Published var authorized = false

    private let health = HKHealthStore()
    private var hrQuery: HKAnchoredObjectQuery?
    private var anchor: HKQueryAnchor?

    override init() {
        super.init()
    }

    var maxHeartRate: Int {
        let age = 28 // 由 ProfileView 更新时可通过 configure(age:) 覆盖
        return Int((208.0 - 0.7 * Double(age)).rounded())
    }

    private var age: Int = 28
    func configure(age: Int) { self.age = age }

    func hrZone() -> Int {
        guard heartRate > 0 else { return 0 }
        let ratio = Double(heartRate) / max(1, Double(208 - 0.7 * Double(age)))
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
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!,
            HKObjectType.workoutType()
        ]
        let write: Set<HKSampleType> = [
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.workoutType()
        ]
        health.requestAuthorization(toShare: write, read: read) { [weak self] ok, _ in
            DispatchQueue.main.async {
                self?.authorized = ok
                if ok {
                    self?.startHeartRate()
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
        guard bpm > 30, bpm < 230 else { return }
        if heartRate != bpm { heartRate = bpm }
    }

    // MARK: - 实时心率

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
        DispatchQueue.main.async { self.heartRate = Int(bpm.rounded()) }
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
    /// 暂停 / 继续会随 active 快照一起传入，并作用到 HKWorkoutSession。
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
            config.locationType = .outdoor
        } else {
            config.activityType = .functionalStrengthTraining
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

    // MARK: - 写入训练

    func saveWorkout(start: Date, end: Date, kcal: Double, distanceKM: Double) {
        let workout = HKWorkout(activityType: .functionalStrengthTraining, start: start, end: end)
        health.save(workout) { _, _ in }

        if kcal > 0, let type = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) {
            let sample = HKQuantitySample(type: type,
                                          quantity: HKQuantity(unit: .kilocalorie(), doubleValue: kcal),
                                          start: start,
                                          end: end)
            health.save(sample) { _, _ in }
        }
        if distanceKM > 0, let type = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) {
            let sample = HKQuantitySample(type: type,
                                          quantity: HKQuantity(unit: .meter(), doubleValue: distanceKM * 1000),
                                          start: start,
                                          end: end)
            health.save(sample) { _, _ in }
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
        guard bpm > 30, bpm < 230 else { return }
        DispatchQueue.main.async {
            if self.heartRate != bpm { self.heartRate = bpm }
            if bpm != self.lastSentHR {
                self.lastSentHR = bpm
                WatchSync.shared.sendHeartRate(bpm)
            }
        }
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
#endif
