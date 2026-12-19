import Foundation
import Combine

enum BreathMode: String, CaseIterable, Identifiable {
    case strength = "力量"
    case cardio = "有氧"
    case rest = "休息"
    var id: String { rawValue }

    /// 原型里的节拍标签
    var chip: String {
        switch self {
        case .strength: return "3-1-3-1 节拍"
        case .cardio: return "2.4-2.4 节拍"
        case .rest: return "4-4 恢复呼吸"
        }
    }
}

struct BreathPhase {
    enum Kind: String, Equatable {
        case inhale, hold, exhale, pause
        var label: String {
            switch self {
            case .inhale: return "吸气"
            case .hold: return "屏息"
            case .exhale: return "呼气"
            case .pause: return "停顿"
            }
        }
    }
    let kind: Kind
    let duration: TimeInterval
    /// 步骤条上的短标签（吸气 / 屏息 / 呼气 / 停顿；有氧与休息为 鼻吸 / 口呼）
    let step: String
    /// 当前相位提示（替代旧 tip）
    let hint: String
}

final class BreathEngine: ObservableObject {
    @Published var mode: BreathMode = .strength
    @Published var phaseIndex: Int = 0
    @Published var progress: Double = 0
    @Published var running: Bool = false

    /// 手表端把 WKInterfaceDevice.current().play(.click) 挂到这里；每次进入吸气触发一次。
    var onInhale: (() -> Void)?

    private var phases: [BreathPhase] = []
    private var timer: Timer?
    private var phaseStarted: Date = Date()
    private var cycleCount = 0

    static func phases(for mode: BreathMode) -> [BreathPhase] {
        switch mode {
        case .strength:
            return [BreathPhase(kind: .inhale, duration: 3, step: "吸气", hint: "下放 · 用鼻子吸气"),
                    BreathPhase(kind: .hold, duration: 1, step: "屏息", hint: "底部稳住核心，别塌腰"),
                    BreathPhase(kind: .exhale, duration: 3, step: "呼气", hint: "发力 · 用嘴缓慢吐气"),
                    BreathPhase(kind: .pause, duration: 1, step: "停顿", hint: "顶峰收紧 · 准备下一次")]
        case .cardio:
            return [BreathPhase(kind: .inhale, duration: 2.4, step: "鼻吸", hint: "跟上步伐 · 用鼻子吸气"),
                    BreathPhase(kind: .exhale, duration: 2.4, step: "口呼", hint: "放松肩颈 · 用嘴呼气")]
        case .rest:
            return [BreathPhase(kind: .inhale, duration: 4, step: "鼻吸", hint: "鼻吸 4 秒 · 帮心率回落"),
                    BreathPhase(kind: .exhale, duration: 4, step: "口呼", hint: "口呼 4 秒 · 肩膀放松")]
        }
    }

    var current: BreathPhase {
        guard !phases.isEmpty else {
            return BreathPhase(kind: .inhale, duration: 3, step: "吸气", hint: "下放 · 用鼻子吸气")
        }
        return phases[phaseIndex % phases.count]
    }

    var phaseLabel: String { current.kind.label }
    var cycleText: String { "第 \(cycleCount + 1) 轮" }
    var phaseSteps: [String] { phases.map { $0.step } }
    /// 当前相位在 steps 里的高亮下标（保证落在 0..<phases.count）
    var activeStep: Int { phases.isEmpty ? 0 : phaseIndex % phases.count }
    var remaining: Int { max(1, Int(ceil(current.duration * (1 - progress)))) }

    /// 与原型一致的等比缩放：吸气 .84→1，屏息 1，呼气 1→.84，停顿 .84；缓入缓出、无过冲。
    var orbScale: CGFloat {
        let e = CGFloat(CubicBezier.ease(progress))
        switch current.kind {
        case .inhale: return 0.84 + 0.16 * e
        case .hold: return 1.0
        case .exhale: return 1.0 - 0.16 * e
        case .pause: return 0.84
        }
    }

    func start(mode: BreathMode) {
        stop()
        self.mode = mode
        self.phases = Self.phases(for: mode)
        self.phaseIndex = 0
        self.cycleCount = 0
        self.progress = 0
        self.running = true
        self.phaseStarted = Date()
        fireInhaleIfNeeded()
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        timer = t
        RunLoop.main.add(t, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        running = false
        progress = 0
    }

    private func tick() {
        guard running, !phases.isEmpty else { return }
        var elapsed = Date().timeIntervalSince(phaseStarted)
        while elapsed >= phases[phaseIndex % phases.count].duration {
            phaseStarted.addTimeInterval(phases[phaseIndex % phases.count].duration)
            phaseIndex += 1
            if phaseIndex >= phases.count {
                phaseIndex = 0
                cycleCount += 1
            }
            elapsed = Date().timeIntervalSince(phaseStarted)
            fireInhaleIfNeeded()
        }
        let duration = phases[phaseIndex % phases.count].duration
        progress = min(1, max(0, elapsed / duration))
    }

    private func fireInhaleIfNeeded() {
        if current.kind == .inhale { onInhale?() }
    }
}

/// 与 CSS `cubic-bezier(.45,.05,.55,.95)` 同一曲线：先用二分求参数 t，再算 y。
enum CubicBezier {
    static func ease(_ x: Double) -> Double {
        let x = min(1, max(0, x))
        let x1 = 0.45, x2 = 0.55, y1 = 0.05, y2 = 0.95
        var lo = 0.0, hi = 1.0, t = x
        for _ in 0..<20 {
            t = (lo + hi) / 2
            let cx = 3 * (1 - t) * (1 - t) * t * x1 + 3 * (1 - t) * t * t * x2 + t * t * t
            if cx < x { lo = t } else { hi = t }
        }
        let cy = 3 * (1 - t) * (1 - t) * t * y1 + 3 * (1 - t) * t * t * y2 + t * t * t
        return cy
    }
}
