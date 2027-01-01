import XCTest

/// 组间恢复自动加组判定引擎的 7 条验收用例（纯逻辑，不需要手表 / HealthKit）。
final class RecoveryAutoSetEngineTests: XCTestCase {

    private func makeEngine(maxHR: Int = 188, warningHigh: Int = 156) -> RecoveryAutoSetEngine {
        let e = RecoveryAutoSetEngine()
        e.startSession(maxHR: maxHR, warningHigh: warningHigh)
        return e
    }

    /// 开始一次休息窗口，并从第 1 秒喂到第 seconds 秒；返回结束时的时间。
    @discardableResult
    private func runRest(_ e: RecoveryAutoSetEngine, from start: Date, seconds: Int,
                         peak: Int = 150, plannedSetsDone: Bool = true,
                         exerciseID: String = "squat",
                         hrv: Double? = nil,
                         bpm: (Int) -> Int) -> Date {
        e.beginRest(peak: peak, plannedSetsDone: plannedSetsDone, exerciseID: exerciseID)
        var now = start
        for s in 1...max(1, seconds) {
            now = start.addingTimeInterval(TimeInterval(s))
            e.tick(bpm: bpm(s), hrv: hrv, now: now)
        }
        return now
    }

    /// 150 → 每秒降 0.8，45 秒时 114（降 36、降速 48/分、≤ 68% HRmax 127.8）
    private func recoveredBPM(_ s: Int) -> Int { Int((150.0 - Double(s) * 0.8).rounded()) }

    // 验收 1：心率回落到位 + 休息满 45s，条件连续保持 20 秒后自动 +1 组
    func test01_AutoAddsAfterHoldWhenRecovered() {
        let e = makeEngine()
        let t0 = Date()
        // beginRest 内部用 Date() 记起点，t0 取在调用前几十微秒，故第 46 秒才满 45s 休息；条件从第 46 秒起累计
        runRest(e, from: t0, seconds: 64, bpm: recoveredBPM)
        XCTAssertNil(e.pending, "条件刚满足不足 20 秒，不应落组")
        XCTAssertEqual(e.autoAdded, 0)
        XCTAssertEqual(e.phase, .qualified)

        let t65 = t0.addingTimeInterval(65)
        e.tick(bpm: recoveredBPM(65), hrv: nil, now: t65)
        XCTAssertNotNil(e.pending, "连续保持满 20 秒后应触发自动加组")
        XCTAssertEqual(e.autoAdded, 1)
        XCTAssertEqual(e.sessionAutoAdded, 1)
        XCTAssertEqual(e.pending?.exerciseID, "squat")
        XCTAssertEqual(e.pending?.headline, "恢复得比计划快 · 已自动加 1 组")
        XCTAssertGreaterThanOrEqual(e.pending?.restSeconds ?? 0, 45)
    }

    // 验收 2：心率回落偏慢（只降 11 bpm）→ 不加组
    func test02_NoAddWhenDropTooSmall() {
        let e = makeEngine()
        runRest(e, from: Date(), seconds: 80, peak: 138, bpm: { _ in 127 })
        XCTAssertNil(e.pending)
        XCTAssertEqual(e.autoAdded, 0)
        XCTAssertTrue(e.hint.contains("回落偏慢"), "实际提示：\(e.hint)")
    }

    // 验收 3：计划组数没做满 → 不加组
    func test03_NoAddWhenPlannedSetsNotDone() {
        let e = makeEngine()
        runRest(e, from: Date(), seconds: 80, plannedSetsDone: false, bpm: recoveredBPM)
        XCTAssertNil(e.pending)
        XCTAssertEqual(e.autoAdded, 0)
        XCTAssertTrue(e.hint.contains("还没做满计划组数"), "实际提示：\(e.hint)")
    }

    // 验收 4：心率仍在安全上限附近（160 bpm）→ 不加组
    func test04_NoAddWhenHeartRateStillHigh() {
        let e = makeEngine()
        runRest(e, from: Date(), seconds: 80, peak: 160, bpm: { _ in 160 })
        XCTAssertNil(e.pending)
        XCTAssertEqual(e.autoAdded, 0)
        XCTAssertTrue(e.hint.contains("安全上限附近"), "实际提示：\(e.hint)")
    }

    // 休息不足 45 秒 → 不加组
    func test05_NoAddBefore45Seconds() {
        let e = makeEngine()
        runRest(e, from: Date(), seconds: 30, bpm: { _ in 110 })
        XCTAssertNil(e.pending)
        XCTAssertEqual(e.autoAdded, 0)
        XCTAssertFalse(e.hint.contains("自动加一组"))
    }

    // 验收 5（后半）：每动作最多 +2 组
    func test06_PerExerciseQuotaMaxTwo() {
        let e = makeEngine()
        var t = Date()
        for _ in 1...3 {
            t = runRest(e, from: t, seconds: 80, bpm: recoveredBPM)
            e.acknowledge()
            t = t.addingTimeInterval(1)
        }
        XCTAssertEqual(e.autoAdded, 2, "同一动作最多自动加 2 组")
        XCTAssertEqual(e.sessionAutoAdded, 2)
    }

    // 整场训练最多 +4 组（跨动作累计）
    func test07_SessionQuotaMaxFour() {
        let e = makeEngine()
        var t = Date()
        for ex in ["squat", "bench"] {
            e.beginExercise()
            for _ in 1...2 {
                t = runRest(e, from: t, seconds: 80, exerciseID: ex, bpm: recoveredBPM)
                e.acknowledge()
                t = t.addingTimeInterval(1)
            }
        }
        XCTAssertEqual(e.sessionAutoAdded, 4)

        e.beginExercise()
        t = runRest(e, from: t, seconds: 80, exerciseID: "row", bpm: recoveredBPM)
        XCTAssertEqual(e.autoAdded, 0, "整场上限 +4 已用完，新动作不能再加")
        XCTAssertEqual(e.sessionAutoAdded, 4)
        XCTAssertFalse(e.pending != nil)
    }

    // 验收 6：HRV（SDNN）比基线高 ≥8% 也能判定恢复良好（即使 HRR 降幅不足 12）
    func test08_HrvRiseCanQualify() {
        let e = makeEngine()
        let t0 = Date()
        // 训练中先见到一次基线 SDNN = 50ms（还没进休息窗口）
        e.tick(bpm: 150, hrv: 50, now: t0.addingTimeInterval(-1))
        // 峰值 138 → 127 只降 11 bpm（HRR 不达标），但 SDNN 55（+10%）达标
        runRest(e, from: t0, seconds: 65, peak: 138, hrv: 55, bpm: { _ in 127 })
        XCTAssertNotNil(e.pending)
        XCTAssertEqual(e.autoAdded, 1)
        let rise = e.pending?.hrvRise ?? 0
        XCTAssertEqual(rise, 0.1, accuracy: 0.001)
    }

    // 验收 7：没有实时心率 → 只倒计时，不判定、不加组
    func test09_NoHeartRateNoAdd() {
        let e = makeEngine()
        runRest(e, from: Date(), seconds: 80, peak: 0, bpm: { _ in 0 })
        XCTAssertNil(e.pending)
        XCTAssertEqual(e.autoAdded, 0)
        XCTAssertTrue(e.hint.contains("没有实时心率"), "实际提示：\(e.hint)")
    }

    // 撤销：配额退回、横幅清空、可再次判定
    func test10_UndoRollsBackQuota() {
        let e = makeEngine()
        let t = runRest(e, from: Date(), seconds: 66, bpm: recoveredBPM)
        XCTAssertEqual(e.autoAdded, 1)
        e.undo()
        XCTAssertNil(e.pending)
        XCTAssertEqual(e.autoAdded, 0)
        XCTAssertEqual(e.sessionAutoAdded, 0)
        XCTAssertTrue(e.hint.contains("撤销"))
        // 同一次休息内条件仍成立，可再次触发
        _ = runRest(e, from: t.addingTimeInterval(1), seconds: 66, bpm: recoveredBPM)
        XCTAssertEqual(e.autoAdded, 1)
    }

    // 结束休息窗口 / 切换动作：状态复位
    func test11_EndRestAndBeginExerciseReset() {
        let e = makeEngine()
        _ = runRest(e, from: Date(), seconds: 66, bpm: recoveredBPM)
        e.endRest()
        XCTAssertEqual(e.phase, .idle)
        XCTAssertTrue(e.hint.isEmpty)
        e.beginExercise()
        XCTAssertEqual(e.autoAdded, 0)
        XCTAssertNil(e.pending)
        e.acknowledge()
    }
}
