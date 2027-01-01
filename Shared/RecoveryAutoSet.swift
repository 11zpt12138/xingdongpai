import Foundation
import Combine

// MARK: - 组间恢复监测 → 自动加一组
//
// 判定只依赖两类「真机上拿得到」的信号：
//  1) 心率回落（HRR）：刚做完一组时的峰值心率 vs 现在的心率，降幅与降速。
//     Cole 1999（NEJM）用「60 秒内下降 ≥12 bpm」作为恢复正常的界值，这里沿用 12 bpm，
//     并要求降速 ≥8 bpm/分钟，避免「本来就没练上去」的假恢复。
//  2) 心率变异性（HRV / SDNN）：上升说明副交感回升 —— 也就是「呼吸变慢、人松下来了」。
//     手表把 SDNN 写进健康 App，我们读最近一条；拿不到就只用信号 1。
//
// 为什么不用「呼吸频率」：watchOS 没有公开的实时呼吸流，respiratoryRate 只在睡眠 / 静息
// 抽样写库，训练中基本拿不到。所以界面上的 4-4 恢复呼吸仍只是引导，判定用上面两条生理信号替代。
//
// 另外两条硬性拦截，避免「越累越加」：
//  - 只有本动作已经做满计划组数才允许加组（还没做满就不该膨胀）；
//  - 当前心率必须已经回落到 68% HRmax 以下，且低于安全上限 10 bpm。

/// 一次休息窗口的上下文
struct RecoveryRestContext: Equatable {
    var exerciseID: String
    var maxHR: Int
    var warningHigh: Int
    /// 本动作是否已做满计划组数
    var plannedSetsDone: Bool
    /// 本动作已经自动加了几组
    var autoAdded: Int
    /// 单个动作最多自动加几组
    var maxAuto: Int = 2
}

/// 自动加组的触发事件（用于横幅与撤销）
struct AutoSetEvent: Identifiable, Equatable {
    let id = UUID()
    let exerciseID: String
    let dropBPM: Int
    let ratePerMin: Double
    let restSeconds: Int
    /// 触发时 HRV 相对基线的涨幅（拿不到 HRV 时为 nil）
    let hrvRise: Double?

    var headline: String { "恢复得比计划快 · 已自动加 1 组" }

    var detail: String {
        var parts: [String] = []
        parts.append("休息 \(restSeconds) 秒，心率回落 \(dropBPM) bpm")
        parts.append("降速 \(Int(ratePerMin.rounded())) bpm/分")
        if let r = hrvRise { parts.append("心率变异性 +\(Int((r * 100).rounded()))%") }
        return parts.joined(separator: " · ")
    }
}

/// 组间恢复判定引擎。所有方法都在主线程调用（界面 1 秒一次的定时器 / 按钮动作），
/// 所以这里不加 @MainActor，避免在 SwiftUI 属性初始化处产生隔离告警。
final class RecoveryAutoSetEngine: ObservableObject {

    enum Phase: Equatable {
        case idle
        /// 休息中，还没达到判定条件
        case resting
        /// 条件已经满足并在持续保持
        case qualified
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var pending: AutoSetEvent?
    @Published private(set) var restSeconds: Int = 0
    @Published private(set) var dropBPM: Int = 0
    @Published private(set) var ratePerMin: Double = 0
    @Published private(set) var hint: String = ""
    /// 本动作已自动加组数（界面展示与撤销都用它）
    @Published private(set) var autoAdded: Int = 0

    /// 条件需要连续保持多久才真正加组（秒），防止心率刚好抖到阈值就加
    var holdSeconds: TimeInterval = 20
    /// 至少休息够多久才允许判定
    var minRestSeconds: TimeInterval = 45
    /// 心率回落门槛（bpm）
    var minDrop: Int = 12
    /// 回落速度门槛（bpm/分钟）
    var minRate: Double = 8

    private var context: RecoveryRestContext?
    private var peakBPM = 0
    private var startedAt: Date?
    private var qualifiedFor: TimeInterval = 0
    private var lastTick: Date?
    private var triggered = false
    private var hrvBaseline: Double?

    // MARK: - 生命周期

    /// 一次训练开始时调用，确定安全上限与最大心率
    func startSession(maxHR: Int, warningHigh: Int) {
        sessionMaxHR = maxHR
        sessionWarningHigh = warningHigh
        resetSessionAutoAdded()
    }

    private var sessionMaxHR: Int = 0
    private var sessionWarningHigh: Int = 0
    /// 本次训练已经自动加过几组（全局上限，防止一口气加太多）
    private(set) var sessionAutoAdded: Int = 0
    var maxPerSession: Int = 4

    private func resetSessionAutoAdded() {
        sessionAutoAdded = 0
        autoAdded = 0
    }

    /// 切换到新的动作：本动作的自动加组配额清零，本次训练的总配额保留
    func beginExercise() {
        autoAdded = 0
        if var c = context { c.autoAdded = 0; context = c }
        triggered = false
        qualifiedFor = 0
        pending = nil
        phase = .idle
        hint = ""
    }

    /// 记一组做完：开始一次休息窗口
    func beginRest(peak: Int, plannedSetsDone: Bool, exerciseID: String, maxAuto: Int = 2) {
        context = RecoveryRestContext(exerciseID: exerciseID,
                                      maxHR: sessionMaxHR,
                                      warningHigh: sessionWarningHigh,
                                      plannedSetsDone: plannedSetsDone,
                                      autoAdded: autoAdded,
                                      maxAuto: maxAuto)
        peakBPM = max(peak, 0)
        startedAt = Date()
        lastTick = startedAt
        qualifiedFor = 0
        triggered = false
        restSeconds = 0
        dropBPM = 0
        ratePerMin = 0
        phase = .resting
        hint = peak > 0 ? "记录完成，开始组间休息" : "没拿到手表心率，本组只做计时"
    }

    /// 结束休息窗口（开始下一组 / 离开动作页）
    func endRest() {
        phase = .idle
        startedAt = nil
        lastTick = nil
        qualifiedFor = 0
        triggered = false
        hint = ""
    }

    /// 用户点掉横幅 / 撤销自动加组
    func acknowledge() {
        pending = nil
    }

    /// 撤销这一次自动加组：把配额退回去，下一次休息还能再判
    func undo() {
        pending = nil
        if autoAdded > 0 { autoAdded -= 1 }
        if sessionAutoAdded > 0 { sessionAutoAdded -= 1 }
        if var c = context { c.autoAdded = autoAdded; context = c }
        triggered = false
        qualifiedFor = 0
        phase = startedAt == nil ? .idle : .resting
        hint = "已撤销这次的自动加组"
    }

    // MARK: - 采样入口（由界面 1 秒一次喂进来）

    func tick(bpm: Int, hrv: Double?, now: Date = Date()) {
        // HRV 基线：取本次训练过程中见到的第一个值
        if let hrv, hrv > 0, hrvBaseline == nil { hrvBaseline = hrv }

        guard let ctx = context, let start = startedAt else { return }
        let previous = lastTick ?? start
        lastTick = now

        // 心率拿不到（手表没连 / 没授权）：只计时，不判定
        guard bpm > 30, bpm < 240, peakBPM > 0 else {
            restSeconds = Int(now.timeIntervalSince(start))
            phase = .resting
            hint = "没有实时心率，无法判断恢复；休息倒计时照常"
            return
        }

        restSeconds = Int(now.timeIntervalSince(start))
        dropBPM = max(0, peakBPM - bpm)
        ratePerMin = dropBPM == 0 ? 0 : Double(dropBPM) / max(1, now.timeIntervalSince(start)) * 60

        let okRest = now.timeIntervalSince(start) >= minRestSeconds
        let okDrop = dropBPM >= minDrop && ratePerMin >= minRate
        let hrvOK: Bool = {
            guard let hrv, hrv > 0, let base = hrvBaseline, base > 0 else { return false }
            return hrv >= base * 1.08
        }()
        let okIntensity = ctx.warningHigh <= 0 || bpm < ctx.warningHigh - 10
        let okRecovered = ctx.maxHR <= 0 || Double(bpm) <= Double(ctx.maxHR) * 0.68
        let okSets = ctx.plannedSetsDone
        let okQuota = ctx.autoAdded < ctx.maxAuto && sessionAutoAdded < maxPerSession

        let qualified = okRest && okIntensity && okRecovered && okSets && okQuota && (okDrop || hrvOK)

        if qualified {
            qualifiedFor += now.timeIntervalSince(previous)
        } else {
            qualifiedFor = 0
        }

        if qualified {
            phase = .qualified
        } else if startedAt != nil {
            phase = .resting
        }

        hint = hintText(okRest: okRest, okDrop: okDrop, hrvOK: hrvOK, okIntensity: okIntensity,
                        okRecovered: okRecovered, okSets: okSets, okQuota: okQuota,
                        bpm: bpm, ctx: ctx)

        if qualified, qualifiedFor >= holdSeconds, !triggered {
            triggered = true
            autoAdded += 1
            sessionAutoAdded += 1
            if var c = context { c.autoAdded = autoAdded; context = c }
            let rise: Double? = {
                guard let hrv, hrv > 0, let base = hrvBaseline, base > 0 else { return nil }
                return hrv / base - 1
            }()
            pending = AutoSetEvent(exerciseID: ctx.exerciseID,
                                   dropBPM: dropBPM,
                                   ratePerMin: ratePerMin,
                                   restSeconds: restSeconds,
                                   hrvRise: rise)
        }
    }

    private func hintText(okRest: Bool, okDrop: Bool, hrvOK: Bool, okIntensity: Bool,
                          okRecovered: Bool, okSets: Bool, okQuota: Bool,
                          bpm: Int, ctx: RecoveryRestContext) -> String {
        if !okSets { return "本动作还没做满计划组数，先按计划完成" }
        if !okQuota { return "这个动作已经自动加过 \(ctx.maxAuto) 组，够了" }
        if !okIntensity { return "当前 \(bpm) bpm 还在安全上限附近，先别加" }
        if !okRecovered { return "心率还没回到 68% HRmax 以内，再等一会" }
        if !okRest { return "刚开始休息，心率正在回落" }
        if okDrop || hrvOK {
            let hold = Int(max(0, holdSeconds - qualifiedFor).rounded())
            return hold > 0 ? "恢复良好，再保持 \(hold) 秒就自动加一组" : "恢复良好"
        }
        return "心率回落偏慢（\(dropBPM) bpm），先按计划组数来"
    }
}
