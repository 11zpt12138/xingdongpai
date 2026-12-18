import Foundation
import Combine

enum BreathMode: String, CaseIterable, Identifiable {
    case strength = "力量"
    case cardio = "有氧"
    case rest = "休息"
    var id: String { rawValue }
}

struct BreathPhase {
    enum Kind: String {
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
}

final class BreathEngine: ObservableObject {
    @Published var mode: BreathMode = .strength
    @Published var phaseIndex: Int = 0
    @Published var progress: Double = 0
    @Published var running: Bool = false

    /// Watch 端把 WKInterfaceDevice.current().play(.click) 挂到这里；每次吸气触发一次。
    var onInhale: (() -> Void)?

    private var phases: [BreathPhase] = []
    private var timer: Timer?
    private var phaseStarted: Date = Date()
    private var cycleCount = 0

    static func phases(for mode: BreathMode) -> [BreathPhase] {
        switch mode {
        case .strength:
            return [BreathPhase(kind: .inhale, duration: 3),
                    BreathPhase(kind: .hold, duration: 1),
                    BreathPhase(kind: .exhale, duration: 3),
                    BreathPhase(kind: .pause, duration: 1)]
        case .cardio:
            return [BreathPhase(kind: .inhale, duration: 2.4),
                    BreathPhase(kind: .exhale, duration: 2.4)]
        case .rest:
            return [BreathPhase(kind: .inhale, duration: 4),
                    BreathPhase(kind: .exhale, duration: 4)]
        }
    }

    var current: BreathPhase {
        guard !phases.isEmpty else { return BreathPhase(kind: .inhale, duration: 3) }
        return phases[phaseIndex % phases.count]
    }

    var phaseLabel: String { current.kind.label }
    var cycleText: String { "第 \(cycleCount + 1) 轮" }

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
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer!, forMode: .common)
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
