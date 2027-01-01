import XCTest

/// 今晚三项改动的模拟器主流程自测：
///   训练页 → 动作详情 → 开练 → 做一组（跳过休息）→ 再做一组 → 休息卡 → 恢复良好自动加 1 组 →
///   撤销这一组回退 → 跳过休息 → 依次走完计划动作 → 完成训练 → 回到首页。
///
/// 依赖模拟器心率注入启动参数 `-simHeartRate`：
///   训练/非休息阶段 152±2 bpm；进入休息后每秒降 1.1 bpm（最低 112），
///   这样「休息 ≥45s + 条件连续保持 20s」后心率回落到 68% HRmax 以内并满足 HRR，自动加组会触发。
final class NightFlowUITests: XCTestCase {

    private var app: XCUIApplication!
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
    }

    // MARK: - 基础工具

    private func log(_ s: String) {
        print("NIGHT_FLOW: " + s)
    }

    private func pause(_ s: TimeInterval) {
        Thread.sleep(forTimeInterval: s)
    }

    private func shot(_ name: String) {
        let screen = XCUIScreen.main.screenshot()
        let att = XCTAttachment(screenshot: screen)
        att.name = name
        att.lifetime = .keepAlways
        add(att)
        if let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let dir = docs.appendingPathComponent("night_shots", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent(name + ".png")
            try? screen.pngRepresentation.write(to: url)
        }
        log("SHOT " + name)
    }

    private func waitFor(_ el: XCUIElement, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if el.exists { return true }
            pause(0.3)
        }
        return el.exists
    }

    /// 贴左边缘的竖向滑动：避开心率曲线的拖动手势，只滚页面
    private func scrollBy(_ delta: CGFloat) {
        let x: CGFloat = 0.03
        let startY: CGFloat = delta < 0 ? 0.74 : 0.34
        let p1 = app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: startY))
        let p2 = app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: startY + delta))
        p1.press(forDuration: 0.05, thenDragTo: p2, withVelocity: .slow, thenHoldForDuration: 0.1)
        pause(0.45)
    }

    /// 把元素滚到可点区域（ScrollView 里在屏幕外的按钮 exists 但 isHittable == false）
    @discardableResult
    private func bringIntoView(_ el: XCUIElement, maxSteps: Int = 10) -> Bool {
        let h = app.frame.height
        for _ in 0..<maxSteps {
            if el.exists && el.isHittable { return true }
            if el.exists {
                let midY = el.frame.midY
                if midY > h - 70 {
                    scrollBy(-0.42)
                } else if midY < 110 {
                    scrollBy(0.42)
                } else if midY > h * 0.86 {
                    scrollBy(-0.2)
                } else {
                    scrollBy(-0.18)
                }
            } else {
                scrollBy(-0.42)
            }
        }
        return el.exists && el.isHittable
    }

    private func button(beginningWith text: String) -> XCUIElement {
        return app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    private func button(containing text: String) -> XCUIElement {
        return app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func staticText(containing text: String) -> XCUIElement {
        return app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// 把当前层级里的文字打一份到日志（整页只取一次快照，避免逐元素查询又慢又容易失配）
    private func logVisibleTexts(_ tag: String) {
        do {
            let snap = try app.snapshot()
            var out: [String] = []
            collectLabels(snap, into: &out)
            let joined = out.joined(separator: " | ")
            let clipped = joined.count > 900 ? String(joined.prefix(900)) + "…" : joined
            log("TEXTS[\(tag)]: " + clipped)
        } catch {
            log("TEXTS[\(tag)]: snapshot error")
        }
    }

    private func collectLabels(_ el: XCUIElementSnapshot, into out: inout [String]) {
        switch el.elementType {
        case .staticText:
            if !el.label.isEmpty { out.append(el.label) }
        case .button:
            if !el.label.isEmpty { out.append("[B]" + el.label) }
        default:
            break
        }
        for c in el.children { collectLabels(c, into: &out) }
    }

    private func dismissSystemPrompts() {
        let labels = ["不允许", "Don’t Allow", "Don't Allow", "Allow", "允许"]
        var calm = 0
        for _ in 0..<14 {
            var handled = false
            for label in labels {
                let pred = NSPredicate(format: "label CONTAINS[c] %@", label)
                let b = app.buttons.matching(pred).firstMatch
                if b.exists && b.isHittable {
                    b.tap()
                    log("dismissed in-app system prompt: " + label)
                    handled = true
                    break
                }
            }
            if !handled {
                for label in labels {
                    let pred = NSPredicate(format: "label CONTAINS[c] %@", label)
                    let b = springboard.buttons.matching(pred).firstMatch
                    if b.exists && b.isHittable {
                        b.tap()
                        log("dismissed springboard system prompt: " + label)
                        handled = true
                        break
                    }
                }
            }
            if handled {
                calm = 0
                pause(0.7)
                continue
            }
            calm += 1
            if calm >= 5 { break }
            pause(0.5)
        }
    }

    // MARK: - 主流程

    func testNightMainFlow() {
        app.launchArguments = ["-simHeartRate"]
        app.launch()
        log("launched")

        // 1) 首页：健康权限弹窗 → 等一下交错入场动画
        pause(3.0)
        dismissSystemPrompts()
        pause(1.2)

        let startBtn = button(beginningWith: "开始锻炼")
        let continueBtn = button(beginningWith: "继续锻炼")
        XCTAssertTrue(waitFor(startBtn, timeout: 40) || waitFor(continueBtn, timeout: 5),
                      "首页未出现「开始锻炼」入口")
        log("HOME_READY startBtn=\(startBtn.exists) continueBtn=\(continueBtn.exists)")
        pause(1.0)
        shot("01_home")
        logVisibleTexts("home")

        // 2) 动作详情：点今日计划第一个动作（行按钮 label 含「组 ×」）
        let planRow = button(containing: "组 ×")
        if bringIntoView(planRow) {
            planRow.tap()
            pause(4.2)
            let detailNav = app.navigationBars.firstMatch
            log("DETAIL_OPEN navBar=\(detailNav.exists) title=\(detailNav.exists ? detailNav.identifier : "-")")
            shot("02_detail")
            logVisibleTexts("detail")
            // 从导航栏区域下拉收起 sheet
            let p1 = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.045))
            let p2 = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.80))
            p1.press(forDuration: 0.1, thenDragTo: p2, withVelocity: .fast, thenHoldForDuration: 0.1)
            pause(1.4)
            if !startBtn.exists && !continueBtn.exists {
                // 兜底：再试一次
                p1.press(forDuration: 0.1, thenDragTo: p2, withVelocity: .fast, thenHoldForDuration: 0.1)
                pause(1.2)
            }
            log("DETAIL_DISMISSED homeBack=\(startBtn.exists || continueBtn.exists)")
        } else {
            log("DETAIL_ROW_MISSING 计划行动作未找到，跳过详情步骤")
        }

        // 3) 开练：首页 → 热身页 → 第一个动作
        let go = continueBtn.exists ? continueBtn : startBtn
        XCTAssertTrue(bringIntoView(go), "首页找不到开练按钮")
        go.tap()
        pause(1.6)

        let warmBtn = app.buttons["完成热身并开始第一个动作"]
        XCTAssertTrue(waitFor(warmBtn, timeout: 12), "未进入热身页")
        log("WARMUP_READY")
        shot("03_warmup")
        XCTAssertTrue(bringIntoView(warmBtn), "热身页开始按钮不可点")
        warmBtn.tap()
        pause(1.6)

        let addBtn = app.buttons["记录一组"]
        XCTAssertTrue(waitFor(addBtn, timeout: 12), "未进入动作页")
        log("EXERCISE_READY")
        pause(0.8)
        shot("04_exercise")
        logVisibleTexts("exercise")

        // 读计划组数：屏幕上「目标 N 组 × R 次 · 组间休息 …」一段
        var plannedSets = 2
        let doseText = staticText(containing: "组间休息")
        if doseText.exists {
            let label = doseText.label
            log("DOSE: " + label)
            if let r = label.range(of: #"目标\s*(\d+)\s*组"#, options: .regularExpression) {
                let digits = label[r].filter { $0.isNumber }
                if let n = Int(digits), n > 0 { plannedSets = n }
            }
        }
        log("PLANNED_SETS=\(plannedSets)")

        // 4) 做一组 → 休息卡（此时未做满计划组数，先跳过休息）
        for i in 0..<max(1, plannedSets) {
            XCTAssertTrue(bringIntoView(addBtn), "第 \(i + 1) 组：+1 组按钮不可点")
            addBtn.tap()
            pause(1.6)

            let skip = app.buttons["跳过休息 · 下一组"]
            XCTAssertTrue(waitFor(skip, timeout: 6), "第 \(i + 1) 组后未出现休息卡")
            let toggle = app.buttons["关闭恢复良好自动加组"]
            log("REST_CARD[\(i + 1)] skip=\(skip.exists) autoAddOn=\(toggle.exists)")
            if i == 0 {
                pause(1.2)
                shot("05_rest")
                logVisibleTexts("rest_first")
            }
            if i < plannedSets - 1 {
                XCTAssertTrue(bringIntoView(skip), "跳过休息按钮不可点")
                skip.tap()
                pause(1.2)
                let stillThere = app.buttons["跳过休息 · 下一组"].exists
                log("REST_SKIPPED[\(i + 1)] cardGone=\(!stillThere)")
            }
        }

        // 5) 最后一组后的休息窗口：等「恢复得比计划快 · 已自动加 1 组」
        let banner = staticText(containing: "恢复得比计划快")
        let bannerBtn = app.buttons["保留 · 继续练"]
        let t0 = Date()
        var appeared = false
        while Date().timeIntervalSince(t0) < 100 {
            if banner.exists || bannerBtn.exists { appeared = true; break }
            pause(0.5)
        }
        let waited = Int(Date().timeIntervalSince(t0).rounded())
        log("WAIT_AUTOSET seconds=\(waited) appeared=\(appeared)")
        if appeared {
            pause(0.9)
            shot("06_autoset_banner")
            logVisibleTexts("autoset")
            let doneBefore = staticTextNumber(prefix: "已做 ")
            let totalBefore = staticTextNumber(prefix: "已练 ")
            log("AFTER_AUTOSET 已做=\(doneBefore) 已练=\(totalBefore) 应到=\(plannedSets + 1)")

            // 6) 撤销这一组 → 组数回退 + 横幅消失
            let undo = app.buttons["撤销这一组"]
            XCTAssertTrue(undo.exists && undo.isHittable, "自动加组横幅的撤销按钮不可点")
            undo.tap()
            pause(1.4)
            let doneAfter = staticTextNumber(prefix: "已做 ")
            log("AFTER_UNDO 已做=\(doneAfter) bannerGone=\(!banner.exists && !bannerBtn.exists)")
            shot("07_after_undo")
            logVisibleTexts("undo")
        } else {
            log("AUTOSET_NOT_TRIGGERED")
            shot("06b_no_banner")
            logVisibleTexts("no_banner")
            let keep = app.buttons["保留 · 继续练"]
            if keep.exists { keep.tap(); pause(0.8) }
        }

        // 7) 跳过休息，依次走完今日计划剩余动作，最后一页点「完成训练」
        let skip2 = app.buttons["跳过休息 · 下一组"]
        if skip2.exists && bringIntoView(skip2) {
            skip2.tap()
            pause(1.0)
            log("REST_SKIPPED_FINAL")
        }

        let nextBtn = app.buttons["开始下一个动作"]
        let finishBtn = app.buttons["完成训练"]
        var advanced = 0
        var finished = false
        for _ in 0..<12 {
            if finishBtn.exists {
                XCTAssertTrue(bringIntoView(finishBtn), "完成训练按钮不可点")
                finishBtn.tap()
                finished = true
                break
            }
            if nextBtn.exists {
                XCTAssertTrue(bringIntoView(nextBtn), "开始下一个动作按钮不可点")
                nextBtn.tap()
                advanced += 1
                pause(1.3)
                log("ADVANCED #\(advanced)")
                continue
            }
            scrollBy(-0.42)
        }
        log("ADVANCE_COUNT=\(advanced) finished=\(finished)")

        pause(2.2)
        let backHome = startBtn.exists || continueBtn.exists
        log("FLOW_DONE finished=\(finished) backHome=\(backHome) appState=\(app.state.rawValue)")
        if let active = app.staticTexts.allElementsBoundByIndex.first(where: { $0.label.contains("训练已保存") || $0.label.contains("总组数") }) {
            log("SUMMARY_TEXT: " + active.label)
        }
        shot("08_finished_home")
        logVisibleTexts("home_after")

        XCTAssertTrue(finished, "未能走到「完成训练」")
        XCTAssertTrue(backHome, "完成训练后未回到首页")
    }

    /// 取屏幕上以固定前缀开头的数字文本（「已做 3 组」「已练 4 组」）
    private func staticTextNumber(prefix: String) -> Int {
        let el = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
        guard el.exists else { return -1 }
        let digits = el.label.filter { $0.isNumber }
        return Int(digits) ?? -1
    }
}
