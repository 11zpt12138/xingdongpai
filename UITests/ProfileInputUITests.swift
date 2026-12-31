import XCTest
import UIKit

/// 个人信息录入（年龄 / 身高 / 体重）两处交互的模拟器实测：
///   1) 点输入框以外的空白区域应收起键盘并让输入框失焦；再点输入框能重新唤起键盘。
///   2) 数字输入框一次点击就能把光标放到要点的那一位（28→38、175→178）。
final class ProfileInputUITests: XCTestCase {

    private var app: XCUIApplication!
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
    }

    // MARK: - 基础工具

    private func log(_ s: String) {
        print("PROFILE_UI_TEST: " + s)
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
            let dir = docs.appendingPathComponent("profile_shots", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent(name + ".png")
            try? screen.pngRepresentation.write(to: url)
        }
        log("SHOT " + name)
    }

    private func textValue(_ field: XCUIElement) -> String {
        return (field.value as? String) ?? ""
    }

    /// 改后的输入框有 accessibilityIdentifier；改前没有，用默认值文本（28 / 175 / 72）定位。
    private func locateField(_ kind: String) -> XCUIElement {
        let byId = app.textFields["profile_" + kind]
        if byId.exists { return byId }
        let defaults: [String: String] = ["age": "28", "height": "175", "weight": "72"]
        let want = defaults[kind] ?? ""
        let all = app.textFields.allElementsBoundByIndex
        for f in all where textValue(f) == want { return f }
        for f in all where (f.placeholderValue ?? "") == want { return f }
        let idx = kind == "age" ? 0 : (kind == "height" ? 1 : 2)
        return idx < all.count ? all[idx] : byId
    }

    private func profileFieldsPresent() -> Bool {
        return app.textFields.count >= 3
    }

    private func waitProfileFields(timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if profileFieldsPresent() { return true }
            pause(0.5)
        }
        return profileFieldsPresent()
    }

    /// 启动 App 直达「我的」页；处理首次启动可能出现的健康权限弹窗，等页面稳定可点。
    @discardableResult
    private func launchProfile() -> Bool {
        app.launchArguments = ["-shot", "profile"]
        app.launch()
        _ = waitProfileFields(timeout: 45)
        settleAfterLaunch()
        guard waitProfileFields(timeout: 15) else {
            let lines = app.debugDescription.split(separator: "\n").prefix(80).map { "PROFILE_UI_TEST: HIER| " + $0 }
            log("profile fields missing; hierarchy:\n" + lines.joined(separator: "\n"))
            XCTFail("未找到年龄/身高/体重输入框")
            return false
        }
        return true
    }

    private func settleAfterLaunch() {
        let labels = ["不允许", "Don’t Allow", "Don't Allow", "Allow", "允许"]
        var calm = 0
        for _ in 0..<30 {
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
                pause(0.6)
                continue
            }
            if profileFieldsPresent() {
                calm += 1
                if calm >= 3 { return }
            } else {
                calm = 0
            }
            pause(0.5)
        }
    }

    private func waitKeyboard(_ present: Bool, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if app.keyboards.element.exists == present { return true }
            pause(0.2)
        }
        return app.keyboards.element.exists == present
    }

    private func keyboardDoneButton() -> XCUIElement? {
        let tb = app.toolbars.buttons["完成"].firstMatch
        if tb.exists { return tb }
        let b = app.buttons["完成"].firstMatch
        if b.exists { return b }
        return nil
    }

    private func closeKeyboardIfNeeded() {
        if !app.keyboards.element.exists { return }
        if let done = keyboardDoneButton() {
            done.tap()
            _ = waitKeyboard(false, timeout: 3)
            return
        }
        let title = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "健身记录")).firstMatch
        if title.exists && title.isHittable {
            title.tap()
            _ = waitKeyboard(false, timeout: 3)
        }
    }

    /// 视觉输入框（含圆角背景框）的位置：改前 TextField 上下各留 8pt / 左右各留 10pt 内边距；
    /// 改后高度直接撑满 44pt，只保留左右各 10pt。
    private func visualBox(of field: XCUIElement) -> CGRect {
        let f = field.frame
        let tall = f.height >= 40
        return f.insetBy(dx: -10, dy: tall ? 0 : -8)
    }

    /// 17pt bold rounded 数字的单字宽度（拿不到截图墨迹时的兜底估算）。
    private func digitAdvance() -> CGFloat {
        let base = UIFont.systemFont(ofSize: 17, weight: .bold)
        if let desc = base.fontDescriptor.withDesign(.rounded) {
            let font = UIFont(descriptor: desc, size: 17)
            let w = ("8" as NSString).size(withAttributes: [.font: font]).width
            if w > 4 && w < 20 { return w }
        }
        return 10.4
    }

    /// 两位数「第一位和第二位之间」的 x：优先从截图量数字墨迹，拿不到时用字体度量兜底。
    private func gapBetweenFirstTwoDigits(of field: XCUIElement, screenshot: XCUIScreenshot) -> CGFloat {
        if let ink = inkBoundsX(of: field, screenshot: screenshot) {
            let digitW = (ink.maxX - ink.minX) / 2.0
            log("ink bounds x=[\(ink.minX), \(ink.maxX)] digitW=\(digitW)")
            return ink.maxX - 1.25 * digitW
        }
        log("ink bounds not detected; fallback to font metric")
        return field.frame.maxX - 1.25 * digitAdvance()
    }

    /// 从截图里量出输入框内数字墨迹的左右边界（单位 point）：不依赖字体度量与文本内边距。
    private func inkBoundsX(of field: XCUIElement, screenshot: XCUIScreenshot) -> (minX: CGFloat, maxX: CGFloat)? {
        guard let cg = screenshot.image.cgImage else { return nil }
        let screenW = app.frame.width
        guard screenW > 0, cg.width > 0 else { return nil }
        let scale = CGFloat(cg.width) / screenW
        let f = field.frame
        let full = CGRect(x: 0, y: 0, width: CGFloat(cg.width), height: CGFloat(cg.height))
        let cropRect = CGRect(x: (f.minX * scale).rounded(.down), y: (f.minY * scale).rounded(.down),
                              width: (f.width * scale).rounded(.up), height: (f.height * scale).rounded(.up)).intersection(full)
        guard !cropRect.isNull, cropRect.width >= 4, cropRect.height >= 4, let crop = cg.cropping(to: cropRect) else { return nil }
        let w = crop.width
        let h = crop.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let drew = data.withUnsafeMutableBytes { (buf: UnsafeMutableRawBufferPointer) -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(crop, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        if !drew { return nil }
        var minCol = -1
        var maxCol = -1
        for x in 0..<w {
            var hit = false
            for y in 0..<h {
                let i = (y * w + x) * 4
                if Int(data[i]) > 140 && Int(data[i + 1]) > 140 && Int(data[i + 2]) > 140 {
                    hit = true
                    break
                }
            }
            if hit {
                if minCol < 0 { minCol = x }
                maxCol = x
            }
        }
        if minCol < 0 { return nil }
        let ox = cropRect.origin.x
        return ((ox + CGFloat(minCol)) / scale, (ox + CGFloat(maxCol) + 1) / scale)
    }

    private func tapPoint(x: CGFloat, y: CGFloat) {
        let origin = app.frame.origin
        let base = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        base.withOffset(CGVector(dx: x - origin.x, dy: y - origin.y)).tap()
    }

    /// 标题区右侧的空白处（已实测能触发根容器点按手势）。
    private func tapHeaderBlank(title: XCUIElement) {
        let y = title.exists ? title.frame.midY : app.frame.height * 0.22
        let x = title.exists ? min(app.frame.width - 24, title.frame.maxX + 70) : app.frame.width * 0.86
        tapPoint(x: x, y: y)
    }

    private func tapDeleteKey(on field: XCUIElement) {
        let kb = app.keyboards
        let candidates: [XCUIElement] = [
            kb.keys["delete"], kb.keys["Delete"],
            kb.buttons["delete"], kb.buttons["Delete"],
            kb.keys["删除"], kb.buttons["删除"]
        ]
        for c in candidates {
            if c.exists && c.isHittable {
                c.tap()
                log("tapped keyboard delete key")
                return
            }
        }
        let labels = kb.keys.allElementsBoundByIndex.map { $0.label }
        log("delete key not found; keyboard keys=" + labels.joined(separator: "|"))
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        log("sent backspace via typeText")
    }

    // MARK: - 现象一：点空白收键盘

    func test01_TapBlankDismissesKeyboard() {
        guard launchProfile() else { return }
        shot("00_profile_page")
        let age = locateField("age")
        let height = locateField("height")
        let weight = locateField("weight")
        let title = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "健身记录")).firstMatch

        // --- 年龄：聚焦 → 点标题区空白 → 应收起 → 再点输入框可重新唤起 ---
        age.tap()
        let ageUp = waitKeyboard(true, timeout: 8)
        log("CHECK focus_age_shows_keyboard = \(ageUp)")
        XCTAssertTrue(ageUp, "点年龄输入框应唤起键盘")
        guard ageUp else { return }
        pause(0.8)
        shot("01_age_focused_keyboard")

        tapHeaderBlank(title: title)
        pause(0.9)
        let ageGone = waitKeyboard(false, timeout: 3)
        shot("02_age_after_tap_title_blank")
        log("CHECK tap_title_blank_dismiss_age = \(ageGone)")
        XCTAssertTrue(ageGone, "点标题区空白后键盘应收起（年龄）")

        age.tap()
        let ageUp2 = waitKeyboard(true, timeout: 8)
        log("CHECK refocus_age_shows_keyboard = \(ageUp2)")
        XCTAssertTrue(ageUp2, "失焦后再点年龄输入框应能唤起键盘")
        pause(0.8)
        shot("03_age_refocused_keyboard")

        if let done = keyboardDoneButton() {
            done.tap()
            pause(0.8)
            let doneOK = waitKeyboard(false, timeout: 3)
            log("CHECK toolbar_done_dismiss_keyboard = \(doneOK)")
            XCTAssertTrue(doneOK, "点键盘上方「完成」应收起键盘")
            shot("04_after_toolbar_done")
        } else {
            log("CHECK toolbar_done_dismiss_keyboard = BUTTON_NOT_FOUND")
            XCTAssertTrue(false, "未找到键盘上方的「完成」按钮")
        }
        closeKeyboardIfNeeded()

        // --- 身高：点输入框唤起 → 点标题文字 → 应收起 ---
        height.tap()
        let heightUp = waitKeyboard(true, timeout: 8)
        log("CHECK focus_height_shows_keyboard = \(heightUp)")
        XCTAssertTrue(heightUp, "点身高输入框应唤起键盘")
        pause(0.8)
        shot("05_height_focused_keyboard")
        if title.exists && title.isHittable {
            title.tap()
        } else {
            tapHeaderBlank(title: title)
        }
        pause(0.9)
        let heightGone = waitKeyboard(false, timeout: 3)
        shot("06_height_after_tap_title_text")
        log("CHECK tap_title_dismiss_height = \(heightGone)")
        XCTAssertTrue(heightGone, "点标题区后键盘应收起（身高）")
        closeKeyboardIfNeeded()

        // --- 体重：点输入框唤起 → 点标题区空白 → 应收起 ---
        weight.tap()
        let weightUp = waitKeyboard(true, timeout: 8)
        log("CHECK focus_weight_shows_keyboard = \(weightUp)")
        XCTAssertTrue(weightUp, "点体重输入框应唤起键盘")
        pause(0.8)
        shot("07_weight_focused_keyboard")
        tapHeaderBlank(title: title)
        pause(0.9)
        let weightGone = waitKeyboard(false, timeout: 3)
        shot("08_weight_after_tap_header_blank")
        log("CHECK tap_header_blank_dismiss_weight = \(weightGone)")
        XCTAssertTrue(weightGone, "点标题区空白后键盘应收起（体重）")
        closeKeyboardIfNeeded()

        // --- 年龄：唤起键盘后点「年龄」标签与输入框之间的卡片空白 → 应收起 ---
        age.tap()
        let ageUp3 = waitKeyboard(true, timeout: 8)
        log("CHECK focus_age_again_shows_keyboard = \(ageUp3)")
        XCTAssertTrue(ageUp3, "点年龄输入框应唤起键盘")
        if ageUp3 {
            tapPoint(x: age.frame.minX - 90, y: age.frame.midY)
            pause(0.9)
            let gone3 = waitKeyboard(false, timeout: 3)
            shot("09_after_tap_card_blank")
            log("CHECK tap_card_blank_dismiss_age = \(gone3)")
            XCTAssertTrue(gone3, "点卡片内空白后键盘应收起")
        }
    }

    // MARK: - 现象二：一次点中光标位

    func test02_AgeCaretBetweenDigitsSingleTap() {
        guard launchProfile() else { return }

        // --- A. 视觉框内下沿（框里、但不在数字那一行）也应一次点中聚焦 ---
        // 改前：可点区只有约 21pt 高的文字行，点框内下沿没任何反应（“点不准”）；改后：整块 44pt 高都可点。
        let age0 = locateField("age")
        let box0 = visualBox(of: age0)
        let pre0 = XCUIScreen.main.screenshot()
        let lowX = gapBetweenFirstTwoDigits(of: age0, screenshot: pre0)
        let lowY = box0.maxY - 6
        log("age box-bottom tap: x=\(lowX) y=\(lowY) fieldFrame=\(age0.frame) visualBox=\(box0)")
        tapPoint(x: lowX, y: lowY)
        let lowUp = waitKeyboard(true, timeout: 5)
        pause(0.8)
        shot("14_age_after_tap_box_bottom")
        log("CHECK age_box_bottom_tap_focus = \(lowUp)")
        XCTAssertTrue(lowUp, "点视觉框内下沿（原文字行之外）也应一次聚焦并弹出键盘")
        if lowUp {
            tapDeleteKey(on: age0)
            pause(0.8)
            shot("15_age_after_box_bottom_delete")
            log("INFO age_box_bottom_tap_after_delete = \(textValue(age0)) (参考项：数字行下方的点按，光标落点由系统决定)")
        }

        // --- B. 点「2」「8」正中间（数字行上）：一次点击把光标放到两位之间，删掉 2 → 输入 3 → 38 ---
        app.terminate()
        pause(1.0)
        guard launchProfile() else { return }
        let age = locateField("age")
        let initial = textValue(age)
        log("age initial=\(initial) frame=\(age.frame)")
        XCTAssertEqual(initial, "28", "默认年龄应为 28")
        let preShot = XCUIScreen.main.screenshot()
        shot("10_age_initial")
        let gapX = gapBetweenFirstTwoDigits(of: age, screenshot: preShot)
        let tapY = age.frame.midY
        log("age tap gap: x=\(gapX) y=\(tapY) fieldFrame=\(age.frame)")
        tapPoint(x: gapX, y: tapY)
        let up = waitKeyboard(true, timeout: 5)
        pause(0.8)
        shot("11_age_after_single_tap_between_2_and_8")
        log("CHECK age_single_tap_focus = \(up)")
        XCTAssertTrue(up, "只点一次「2」和「8」之间就应聚焦并弹出键盘")

        if up {
            tapDeleteKey(on: age)
            pause(0.8)
            let afterDel = textValue(age)
            shot("12_age_after_delete_key")
            log("CHECK age_after_delete = \(afterDel) (expect 8)")
            XCTAssertEqual(afterDel, "8", "光标应落在「2」「8」之间，删除键删掉的是 2")

            age.typeText("3")
            pause(0.8)
            let afterType = textValue(age)
            shot("13_age_after_type_3")
            log("CHECK age_after_type_3 = \(afterType) (expect 38)")
            XCTAssertEqual(afterType, "38", "再输入 3 应得到 38")
        } else {
            log("CHECK age_after_delete = SKIPPED(no keyboard)")
            log("CHECK age_after_type_3 = SKIPPED(no keyboard)")
            XCTAssertTrue(false, "未聚焦，无法继续删除/输入验证（改前预期现象）")
        }
    }

    func test03_HeightCaretAtEndSingleTap() {
        guard launchProfile() else { return }
        let height = locateField("height")
        let initial = textValue(height)
        log("height initial=\(initial) frame=\(height.frame)")
        XCTAssertEqual(initial, "175", "默认身高应为 175")
        shot("20_height_initial")

        let box = visualBox(of: height)
        let endX = height.frame.maxX - 2
        let tapY = box.maxY - 6
        log("height tap end: x=\(endX) y=\(tapY) visualBox=\(box)")
        tapPoint(x: endX, y: tapY)
        let up = waitKeyboard(true, timeout: 5)
        pause(0.8)
        shot("21_height_after_single_tap_at_end")
        log("CHECK height_single_tap_focus = \(up)")
        XCTAssertTrue(up, "只点一次末位就应聚焦并弹出键盘")

        if up {
            tapDeleteKey(on: height)
            pause(0.8)
            let afterDel = textValue(height)
            shot("22_height_after_delete_key")
            log("CHECK height_after_delete = \(afterDel) (expect 17)")
            XCTAssertEqual(afterDel, "17", "光标应在末位，删除键删掉最后一个 5")

            height.typeText("8")
            pause(0.8)
            let afterType = textValue(height)
            shot("23_height_after_type_8")
            log("CHECK height_after_type_8 = \(afterType) (expect 178)")
            XCTAssertEqual(afterType, "178", "再输入 8 应得到 178")
        } else {
            log("CHECK height_after_delete = SKIPPED(no keyboard)")
            log("CHECK height_after_type_8 = SKIPPED(no keyboard)")
            XCTAssertTrue(false, "未聚焦，无法继续删除/输入验证（改前预期现象）")
        }
    }

    // MARK: - 键盘类型 / 单位 / 输入框右侧内边距落点

    func test04_KeyboardTypesUnitsAndRightPaddingTap() {
        guard launchProfile() else { return }
        for u in ["岁", "cm", "kg"] {
            let ok = app.staticTexts[u].firstMatch.exists
            log("CHECK unit_\(u)_shown = \(ok)")
            XCTAssertTrue(ok, "单位 \(u) 应固定显示在输入框右侧")
        }
        let kinds = ["age", "height", "weight"]
        let expectDot = ["age": false, "height": false, "weight": true]
        for kind in kinds {
            let f = locateField(kind)
            f.tap()
            let up = waitKeyboard(true, timeout: 8)
            if !up {
                log("CHECK keyboard_type_\(kind) = NO_KEYBOARD")
                XCTAssertTrue(false, "\(kind) 键盘未弹出")
                continue
            }
            pause(0.9)
            let labels = app.keyboards.keys.allElementsBoundByIndex.map { $0.label }
            let hasDot = labels.contains(".") || labels.contains(",")
            shot("30_\(kind)_keyboard")
            log("CHECK keyboard_type_\(kind): dotKey=\(hasDot) labels=\(labels.joined(separator: "|"))")
            XCTAssertEqual(hasDot, expectDot[kind] ?? false, "\(kind) 键盘类型不符（期望小数点键=\(expectDot[kind] ?? false)）")
            closeKeyboardIfNeeded()
            pause(0.4)
        }

        // 视觉框右侧内边距（数字右边那 10pt）也应一次点中聚焦，且光标落在末尾
        let age = locateField("age")
        let stripX = age.frame.maxX - 5
        let stripY = age.frame.midY
        log("strip tap: x=\(stripX) y=\(stripY) fieldFrame=\(age.frame)")
        tapPoint(x: stripX, y: stripY)
        let stripUp = waitKeyboard(true, timeout: 5)
        pause(0.8)
        shot("31_age_after_tap_right_padding")
        log("CHECK age_right_padding_tap_focus = \(stripUp)")
        XCTAssertTrue(stripUp, "点输入框右侧内边距（数字右边 10pt 内）也应聚焦")
        if stripUp {
            age.typeText("5")
            pause(0.8)
            let v = textValue(age)
            shot("32_age_right_padding_typed_5")
            log("CHECK age_right_padding_caret_at_end = \(v) (expect 285)")
            XCTAssertEqual(v, "285", "点右侧内边距聚焦后光标应在末尾")
        }
    }
}
