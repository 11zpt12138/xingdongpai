import Foundation
#if os(iOS)
import UIKit
#endif
#if os(watchOS)
import WatchKit
#endif

enum Haptics {
    /// 吸气瞬间的提醒只在 Apple Watch 上震动；iPhone 端不再震（避免运动时手机跟着响）。
    static func inhale() {
        #if os(watchOS)
        let device = WKInterfaceDevice.current()
        device.play(.notification)
        // 通知触感后紧跟一次清晰的上行触感，幅度略大一点，吸气瞬间更容易感知
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            device.play(.directionUp)
        }
        #endif
    }

    /// 任意按钮按下时的轻触反馈（iPhone 轻震 / Watch 轻点）
    static func tap() {
        #if os(watchOS)
        WKInterfaceDevice.current().play(.click)
        #elseif os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.75)
        #endif
    }

    static func success() {
        #if os(watchOS)
        WKInterfaceDevice.current().play(.success)
        #elseif os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        #endif
    }

    /// 心率超过安全上限时的单次警报震动（由 HealthKitManager 每 1.8 秒重复调用，形成连续震动）
    static func heartAlertPulse() {
        #if os(watchOS)
        let device = WKInterfaceDevice.current()
        device.play(.notification)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            device.play(.directionUp)
        }
        #elseif os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
        #endif
    }

    /// 重量超过平均水平时的庆祝触感
    static func praise() {
        #if os(watchOS)
        let device = WKInterfaceDevice.current()
        device.play(.success)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            device.play(.directionUp)
        }
        #elseif os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        #endif
    }
}
