import Foundation
import WatchConnectivity
import Combine

/// 手机与手表之间双向同步。无云端，全部走 WatchConnectivity。
final class WatchSync: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchSync()

    @Published var isReachable = false
    @Published var lastSync: Date?
    #if os(iOS)
    /// 是否已与 Apple Watch 配对、且手表上已安装本 App
    @Published var isPaired = false
    @Published var isWatchAppInstalled = false
    /// 面向用户的「已连接 Apple Watch」状态：已配对并安装，或当前可达
    var isWatchConnected: Bool {
        isReachable || (isPaired && isWatchAppInstalled)
    }
    #endif

    private weak var store: DataStore?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private weak var health: HealthKitManager?
    /// 手机端：把收到的手表实时心率写回 HealthKitManager；
    /// 手表端：快照到达时同步当前训练状态并启动 / 停止 HKWorkoutSession（即使 App 在后台被唤醒）
    func bindHealth(_ manager: HealthKitManager) { self.health = manager }

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(onLocalChange(_:)),
                                               name: XDDataDidChange,
                                               object: nil)
    }

    func bind(_ store: DataStore) {
        self.store = store
        activate()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        if session.delegate !== self { session.delegate = self }
        if session.activationState != .activated { session.activate() }
        refresh(from: session)
    }

    private func refresh(from session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
            #if os(iOS)
            self.isPaired = session.isPaired
            self.isWatchAppInstalled = session.isWatchAppInstalled
            #endif
        }
    }

    // MARK: - 发送

    @objc private func onLocalChange(_ note: Notification) {
        guard let payload = note.object as? SyncPayload else { return }
        send(payload)
    }

    func send(_ payload: SyncPayload) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        guard let data = try? encoder.encode(payload) else { return }
        let context: [String: Any] = ["payload": data, "at": payload.updatedAt.timeIntervalSince1970]
        do {
            try session.updateApplicationContext(context)
            markSynced()
        } catch {
            session.transferUserInfo(context)
            markSynced()
        }
    }

    private func markSynced() {
        DispatchQueue.main.async { self.lastSync = Date() }
    }

    // MARK: - 实时心率与吸气震动（短消息，不覆盖训练快照）

    /// 手表实时心率 → 手机（训练中由 HKWorkoutSession 实时采集）
    func sendHeartRate(_ bpm: Int) {
        #if os(watchOS)
        guard bpm > 0, WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        let msg: [String: Any] = ["heartRate": bpm]
        if session.isReachable {
            session.sendMessage(msg, replyHandler: nil) { _ in
                session.transferUserInfo(msg)
            }
        } else {
            session.transferUserInfo(msg)
        }
        #endif
    }

    /// 吸气瞬间：手机端把震动转给 Apple Watch（自身不震）；手表端直接本地震动。
    func pulseInhaleHaptic() {
        #if os(iOS)
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        session.sendMessage(["inhale": 1], replyHandler: nil, errorHandler: nil)
        #elseif os(watchOS)
        Haptics.inhale()
        #endif
    }

    // MARK: - 接收

    private func handle(_ context: [String: Any]) {
        #if os(watchOS)
        if let v = context["inhale"] as? Int, v > 0 {
            DispatchQueue.main.async { Haptics.inhale() }
            return
        }
        #endif
        #if os(iOS)
        if let bpm = context["heartRate"] as? Int, bpm > 0 {
            DispatchQueue.main.async { self.health?.applyWatchHeartRate(bpm) }
            return
        }
        #endif
        guard let data = context["payload"] as? Data,
              let payload = try? decoder.decode(SyncPayload.self, from: data) else { return }
        DispatchQueue.main.async {
            guard let store = self.store, store.apply(payload) else { return }
            self.health?.updateActive(store.active)
            #if os(watchOS)
            // 训练开始时即使手表 App 未打开（被 WatchConnectivity 唤醒），也立刻启动对应运动模式的 HKWorkoutSession
            self.health?.setLiveWorkout(active: store.hasFullAccess ? store.active : nil)
            #endif
            self.lastSync = Date()
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        refresh(from: session)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        handle(applicationContext)
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String : Any] = [:]) {
        handle(userInfo)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        handle(message)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String : Any], replyHandler: @escaping ([String : Any]) -> Void) {
        handle(message)
        replyHandler(["ok": true])
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        refresh(from: session)
    }

    #if os(iOS)
    func sessionWatchStateDidChange(_ session: WCSession) {
        refresh(from: session)
    }
    #endif

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif
}
