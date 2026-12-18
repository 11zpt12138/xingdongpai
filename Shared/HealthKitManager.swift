import Foundation
import HealthKit
import Combine

final class HealthKitManager: ObservableObject {
    @Published var heartRate: Int = 0
    @Published var activeEnergy: Double = 0
    @Published var distanceKM: Double = 0
    @Published var authorized = false

    private let health = HKHealthStore()
    private var hrQuery: HKAnchoredObjectQuery?
    private var anchor: HKQueryAnchor?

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
                }
            }
        }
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
