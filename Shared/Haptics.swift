import Foundation
#if os(iOS)
import UIKit
#endif
#if os(watchOS)
import WatchKit
#endif

enum Haptics {
    /// 每次吸气触发一次：Apple Watch 用最明显的通知触感，并补一次方向触感让振动更清晰；iPhone 强反馈。
    static func inhale() {
        #if os(watchOS)
        let device = WKInterfaceDevice.current()
        device.play(.notification)
        // 通知触感后紧跟一次清晰的上行触感，幅度略大一点，吸气瞬间更容易感知
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            device.play(.directionUp)
        }
        #elseif os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.prepare()
        generator.impactOccurred(intensity: 0.95)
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
}
