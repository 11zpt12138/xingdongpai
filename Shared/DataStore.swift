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

    private let defaults = UserDefaults.standard
    private let snapshotKey = "xingdongpai.snapshot.v1"
    private var lastApplied: Date = .distantPast
    private var applying = false

    init() {
        load()
    }

    // MARK: - 持久化

    func snapshot() -> SyncPayload {
        SyncPayload(profile: profile, sets: sets, cardio: cardio, active: active, isPro: isPro,
                    hapticOn: hapticOn, myPlan: myPlan, updatedAt: Date())
    }

    private func load() {
        guard let data = defaults.data(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(SyncPayload.self, from: data) else {
            isPro = defaults.bool(forKey: "xingdongpai.pro")
            hapticOn = defaults.object(forKey: "xingdongpai.hapticOn") as? Bool ?? true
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
        if let plan = decoded.myPlan {
            myPlan = plan
        } else if let planData = defaults.data(forKey: "xingdongpai.myPlan"),
                  let plan = try? JSONDecoder().decode(MyPlan.self, from: planData) {
            myPlan = plan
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

    /// 收到另一台设备的快照时调用：只落盘，不再广播，避免 ping-pong。
    func apply(_ payload: SyncPayload) {
        guard payload.updatedAt > lastApplied else { return }
        applying = true
        profile = payload.profile
        sets = payload.sets
        cardio = payload.cardio
        active = payload.active
        isPro = payload.isPro
        hapticOn = payload.hapticOn ?? hapticOn
        if let plan = payload.myPlan { myPlan = plan }
        lastApplied = payload.updatedAt
        persist(payload)
        applying = false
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
        var s = active ?? ActiveSession()
        s.mode = "strength"
        s.exerciseID = exerciseID
        s.cardioKind = nil
        s.startedAt = Date()
        s.setsDone = 0
        active = s
        save()
    }

    func addSet(exerciseID: String, reps: Int, weight: Double) {
        let ex = ExerciseLibrary.byID(exerciseID)
        let kcal = ex.map { $0.met * weight * 0.0175 * 60 } ?? 0
        sets.append(WorkoutSet(exerciseID: exerciseID, reps: reps, weight: weight, kcal: kcal))
        if active?.mode == "strength" {
            active?.setsDone += 1
            active?.kcal += kcal
            active?.exerciseID = exerciseID
        }
        save()
    }

    func startCardio(kind: String) {
        active = ActiveSession(mode: "cardio", cardioKind: kind, startedAt: Date())
        save()
    }

    func updateCardio(distanceKM: Double, kcal: Double, avgHR: Int) {
        guard active?.mode == "cardio" else { return }
        active?.distanceKM = distanceKM
        active?.kcal = kcal
        if avgHR > 0 { active?.avgHR = avgHR }
        save()
    }

    @discardableResult
    func finishCardio() -> CardioRecord? {
        guard let a = active, a.mode == "cardio" else { return nil }
        let rec = CardioRecord(kind: a.cardioKind ?? "跑步",
                               seconds: Int(Date().timeIntervalSince(a.startedAt)),
                               distanceKM: a.distanceKM,
                               kcal: a.kcal,
                               avgHR: a.avgHR)
        cardio.append(rec)
        active = nil
        save()
        return rec
    }

    func finishSession() {
        active = nil
        save()
    }

    func resetAll() {
        profile = UserProfile()
        sets = []
        cardio = []
        active = nil
        save()
    }
}
