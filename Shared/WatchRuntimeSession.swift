import Foundation

#if os(watchOS)
import WatchKit

/// 手表端延长运行时（Extended Runtime Session）管理：
/// 独立呼吸引导没有 HKWorkoutSession 时，息屏 / 落腕后 App 会被挂起，震动就会停止。
/// 通过 Info.plist 的 WKBackgroundModes = mindfulness 申请延长运行，用户放下手腕后仍能按呼吸节拍震动。
/// 必须是 App 级单例并由自身持有 delegate，避免随 SwiftUI 页面销毁而失效。
final class WatchRuntimeSession: NSObject, ObservableObject, WKExtendedRuntimeSessionDelegate {
    static let shared = WatchRuntimeSession()

    private var session: WKExtendedRuntimeSession?

    private override init() {
        super.init()
    }

    var isRunning: Bool {
        session?.state == .running
    }

    /// 开始（幂等）：已在运行时不重复创建
    func start() {
        if let s = session, s.state == .running || s.state == .scheduled { return }
        let s = WKExtendedRuntimeSession()
        s.delegate = self
        session = s
        s.start()
    }

    /// 结束并释放；页面关闭或离开呼吸页时调用
    func stop() {
        session?.invalidate()
        session = nil
    }

    // MARK: - WKExtendedRuntimeSessionDelegate

    func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        // 系统即将强制结束会话：不做额外处理，用户回到前台时会重新 start()
    }

    func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession,
                                didInvalidateWithReason reason: WKExtendedRuntimeSessionInvalidationReason,
                                error: Error?) {
        if session === extendedRuntimeSession {
            session = nil
        }
    }
}
#endif
