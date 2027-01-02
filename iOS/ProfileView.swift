import SwiftUI
import UIKit

struct ProfileView: View {
    @EnvironmentObject var data: DataStore
    @EnvironmentObject var purchase: PurchaseManager
    @EnvironmentObject var health: HealthKitManager

    @State private var draft = UserProfile()
    @State private var showPaywall = false
    @State private var showGuide = false
    @State private var ageText = ""
    @State private var heightText = ""
    @State private var weightText = ""
    // 保存反馈：按钮变「已保存」、顶部 Toast、按钮下方保留上次保存时间
    @State private var savedRecently = false
    @State private var showSavedToast = false
    @State private var savedToastText = "资料已保存，训练建议已更新"
    @State private var lastSavedSummary = ""
    @State private var saveTick = 0
    @State private var hideSavedWork: DispatchWorkItem?

    private enum Field: Hashable {
        case age, height, weight

        var identifier: String {
            switch self {
            case .age: return "profile_age"
            case .height: return "profile_height"
            case .weight: return "profile_weight"
            }
        }
    }
    @State private var focused: Field?
    /// 刚点了数字行的时间戳：用来防「行内点击后又被外层空白点击立刻清焦点」
    @State private var rowTapAt: Date = .distantPast

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        brandHeader

                        // 基础资料：年龄 / 身高 / 体重 可直接点数字用键盘输入
                        VStack(spacing: 0) {
                            Picker("性别", selection: $draft.gender) {
                                Text("男").tag("男"); Text("女").tag("女")
                            }
                            .pickerStyle(.segmented)
                            .padding(.bottom, 6)

                            numberRow("年龄", text: $ageText, unit: "岁", placeholder: "28",
                                      field: .age, keyboard: .numberPad)
                            Divider().background(Color.white.opacity(0.08))
                            numberRow("身高", text: $heightText, unit: "cm", placeholder: "175",
                                      field: .height, keyboard: .numberPad)
                            Divider().background(Color.white.opacity(0.08))
                            numberRow("体重", text: $weightText, unit: "kg", placeholder: "72",
                                      field: .weight, keyboard: .decimalPad)

                            Text("点年龄 / 身高 / 体重那一行任意位置都能改数字，编辑时点空白处键盘自动收起")
                                .font(.caption2)
                                .foregroundColor(.xdSub)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 6)

                            Picker("目标", selection: $draft.goal) {
                                Text("减脂").tag("减脂")
                                Text("增肌").tag("增肌")
                                Text("塑形").tag("塑形")
                                Text("健康").tag("健康")
                            }
                            .pickerStyle(.segmented)
                            .padding(.top, 10)

                            Text("训练阶段（系统按「阶段 × BMI」推荐今日计划）")
                                .font(.caption2)
                                .foregroundColor(.xdSub)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 12)
                            Picker("训练阶段", selection: $draft.trainingLevel) {
                                ForEach(TrainingLevel.allCases) { lv in
                                    Text(lv.rawValue).tag(lv.rawValue)
                                }
                            }
                            .pickerStyle(.segmented)
                            Text("\(draft.level.weeklyText)；\(draft.level.prescription)。\(draft.level.detail)")
                                .font(.caption2)
                                .foregroundColor(.xdSub)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 6)
                        }
                        .foregroundColor(.xdText)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("科学身体数据").font(.headline).foregroundColor(.xdText)
                            HStack { Text("BMI"); Spacer(); Text(String(format: "%.1f", draft.bmi)).foregroundColor(bmiColor) }
                            HStack {
                                Text("BMI 分级（中国成人标准）")
                                Spacer()
                                Text("\(draft.bmiCategory.rawValue) · \(draft.bmiCategory.rangeText)")
                                    .foregroundColor(bmiColor)
                            }
                            HStack {
                                Text("建议体脂率")
                                Spacer()
                                Text(String(format: "%.0f–%.0f%%", draft.healthyBodyFatRange.lowerBound, draft.healthyBodyFatRange.upperBound))
                                    .foregroundColor(.xdAmber)
                            }
                            HStack { Text("参考目标体脂"); Spacer(); Text(String(format: "%.0f%%", draft.suggestedBodyFat)).foregroundColor(.xdRed) }
                            Text("BMI 分级：<18.5 偏瘦、18.5–23.9 正常、24.0–27.9 超重、≥28.0 肥胖（WS/T 428-2013）。今日计划会按阶段与 BMI 分级调整动作选择、次数、组间休息与有氧：\(draft.bmiCategory.adjustment)")
                                .font(.caption2).foregroundColor(.xdSub)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("参考：男性必需体脂 3–5%、健康 10–20%；女性必需 10–13%、健康 18–28%。BMI 仅作粗略筛查，不替代医学检查。")
                                .font(.caption2).foregroundColor(.xdSub)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard2))

                        Button { save() } label: {
                            HStack(spacing: 8) {
                                Image(systemName: savedRecently ? "checkmark.circle.fill" : "square.and.arrow.down.fill")
                                    .symbolEffect(.bounce, value: saveTick)
                                Text(savedRecently ? "已保存" : "保存资料")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(JellyButtonStyle(tint: savedRecently ? .green : .xdRed))
                        .accessibilityLabel(savedRecently ? "资料已保存" : "保存资料")

                        if !lastSavedSummary.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.seal.fill").foregroundColor(.green)
                                Text(lastSavedSummary)
                                    .font(.caption).foregroundColor(.xdSub)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 4)
                            .transition(.opacity)
                        }

                        if !data.isPro {
                            trialCard
                        }

                        if !data.isPro {
                            Button { showPaywall = true } label: {
                                HStack {
                                    Image(systemName: "crown.fill")
                                    VStack(alignment: .leading) {
                                        Text("解锁专业版").font(.headline)
                                        Text("\(purchase.displayPriceText) 买断永久使用").font(.caption)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                }
                                .padding(.horizontal, 16)
                            }
                            .buttonStyle(JellyButtonStyle(tint: .xdAccent))
                        }

                        // 恢复购买：已解锁或只读模式都可用（换机 / 重装后恢复）
                        Button { Task { await purchase.restore() } } label: {
                            Text("恢复购买").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(JellyButtonStyle(tint: .xdCard2))

                        // 使用引导：随时可以再看一遍教程（启动时是否自动弹由教程里的开关决定）
                        Button { showGuide = true } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.circle.fill")
                                Text("使用引导")
                                Spacer()
                                Text("教程").font(.caption).opacity(0.7)
                                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                            }
                            .padding(.horizontal, 16)
                        }
                        .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .overlay(alignment: .top) {
                    if showSavedToast {
                        savedToast
                            .padding(.top, 8)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
            }
            // 点输入框以外的任意空白处收起键盘并让输入框失焦（输入框、按钮、分段选择仍优先响应自己的点击）
            .contentShape(Rectangle())
            .onTapGesture {
                // 刚点过数字行（0.3s 内）就不要清焦点，否则行内点击会被这一下立刻取消
                if Date().timeIntervalSince(rowTapAt) < 0.3 { return }
                focused = nil
            }
            .navigationTitle("我的")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { focused = nil }
                        .fontWeight(.semibold)
                        .foregroundColor(.xdRed)
                        .buttonStyle(PressablePlainStyle())
                }
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .fullScreenCover(isPresented: $showGuide) { OnboardingGuideView() }
            .onAppear {
                draft = data.profile
                syncTexts(with: draft)
            }
            .onDisappear { hideSavedWork?.cancel() }
        }
    }

    private var savedToast: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
            Text(savedToastText)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.xdText)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.green.opacity(0.55), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.35), radius: 14, y: 6)
        .padding(.horizontal, 16)
    }

    // MARK: - 顶部品牌与试用状态

    private var brandHeader: some View {
        VStack(spacing: 6) {
            Circle().fill(LinearGradient(colors: [.xdRed, .xdAmber], startPoint: .top, endPoint: .bottom))
                .frame(width: 68, height: 68)
                .overlay(Image(systemName: "person.fill").font(.title).foregroundColor(.xdText))
            Text(brandTitle)
                .font(.headline).foregroundColor(.xdText)
            Text(brandSubtitle)
                .font(.caption).foregroundColor(data.trialActive ? .xdAccentHi : .xdAmber)
        }
        .padding(.top, 8)
    }

    private var brandTitle: String {
        if data.isPro { return "健身记录 · 专业版" }
        if data.trialActive { return "健身记录 · 专业版试用" }
        return "健身记录 · 只读模式"
    }

    private var brandSubtitle: String {
        if data.isPro { return "已永久解锁" }
        if data.trialActive { return "免费试用中 · 还剩 \(data.trialLeftText)" }
        return "\(data.trialDays) 天试用已结束 · 可查看记录 · ¥2 买断永久使用"
    }

    private var trialCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: data.trialActive ? "clock.fill" : "lock.fill")
                .font(.title3)
                .foregroundColor(data.trialActive ? .xdAccentHi : .xdAmber)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 4) {
                Text(data.trialActive ? "专业版免费试用中" : "专业版试用已结束 · 只读模式")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.xdText)
                if data.trialActive {
                    Text("还剩 \(data.trialLeftText)。试用期内可完整体验训练记录、每周计划、呼吸引导与手表震动；到期后进入只读模式，仍可查看历史记录、动作库、往期统计与年度日历，解锁 ¥2 即可继续训练。")
                        .font(.caption)
                        .foregroundColor(.xdSub)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("历史训练记录、动作库、往期统计与年度日历仍可查看；开始新训练、新增或修改记录需解锁专业版。¥2 一次买断，不是订阅，不会自动续费。")
                        .font(.caption)
                        .foregroundColor(.xdSub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard2))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke((data.trialActive ? Color.xdAccent : Color.xdAmber).opacity(0.28), lineWidth: 1)
        )
    }

    // MARK: - 可输入数字行

    private func numberRow(_ title: String, text: Binding<String>, unit: String, placeholder: String,
                           field: Field, keyboard: UIKeyboardType) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.xdText)
            Spacer(minLength: 8)
            // 原生数字输入框撑满整块视觉框（124×44，文字/光标落位与改前一致）：
            // 点在数字哪一位、光标就落在哪一位（按点击 x 算字符边界），点内边距也一样聚焦。
            NumberField(text: text,
                        placeholder: placeholder,
                        keyboard: keyboard,
                        identifier: field.identifier,
                        isFocused: focused == field,
                        onFocus: { if focused != field { focused = field } },
                        onBlur: { if focused == field { focused = nil } },
                        onDone: { focused = nil },
                        onTextChange: { applyTyped(field: field, raw: $0) })
                .frame(width: 124, height: 44)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.xdCard2))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(focused == field ? Color.xdRed.opacity(0.75) : Color.white.opacity(0.08),
                            lineWidth: focused == field ? 1.4 : 1)
            )
            Text(unit)
                .font(.caption.weight(.semibold))
                .foregroundColor(.xdSub)
                .frame(width: 24, alignment: .leading)
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        // 整行可点：点标题、点单位、点行里任意空白都进入这一项的编辑（点数字本身仍按点到的那一位落光标）
        .onTapGesture {
            guard focused != field else { return }
            rowTapAt = Date()
            Haptics.tap()
            focused = field
        }
        .accessibilityElement(children: .contain)
        .accessibilityHint("点这一行任意位置都能编辑\(title)")
    }

    /// 输入时即时更新草稿与 BMI（不打断输入过程，最终范围在保存时校正）
    private func applyTyped(field: Field, raw: String) {
        switch field {
        case .age:
            if let v = Int(raw), v > 0 { draft.age = v }
        case .height:
            if let v = Double(raw), v > 0 { draft.height = v }
        case .weight:
            if let v = Double(raw), v > 0 { draft.weight = v }
        }
    }

    private func syncTexts(with p: UserProfile) {
        ageText = "\(p.age)"
        heightText = fmt(p.height)
        weightText = fmt(p.weight)
    }

    private func fmt(_ v: Double) -> String {
        v == v.rounded() ? String(format: "%.0f", v) : String(format: "%.1f", v)
    }

    private var bmiColor: Color {
        switch draft.bmi {
        case ..<18.5: return .xdBlue
        case ..<24: return .green
        case ..<28: return .xdAmber
        default: return .xdRed
        }
    }

    private func save() {
        let rawAge = Int(ageText) ?? draft.age
        let rawHeight = Double(heightText) ?? draft.height
        let rawWeight = Double(weightText) ?? draft.weight
        let age = min(max(rawAge, 10), 90)
        let height = min(max(rawHeight, 120), 220)
        let weight = min(max(rawWeight, 30), 200)
        let adjusted = rawAge != age || rawHeight != height || rawWeight != weight
        draft.age = age
        draft.height = height
        draft.weight = weight
        ageText = "\(age)"
        heightText = fmt(height)
        weightText = fmt(weight)
        focused = nil

        data.updateProfile(draft)
        health.configure(profile: draft)
        Haptics.success()

        let time = Date().formatted(date: .omitted, time: .shortened)
        let toast = adjusted
            ? "已保存，并把数值校正到 10–90 岁 / 120–220 cm / 30–200 kg"
            : "资料已保存，训练建议已更新"
        saveTick += 1
        withAnimation(.spring(response: 0.30, dampingFraction: 0.72)) {
            savedRecently = true
            showSavedToast = true
            savedToastText = toast
            lastSavedSummary = "已保存 \(time) · 训练建议与 BMI 已更新"
        }

        hideSavedWork?.cancel()
        let work = DispatchWorkItem {
            withAnimation(.easeOut(duration: 0.25)) {
                savedRecently = false
                showSavedToast = false
            }
        }
        hideSavedWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }
}


// MARK: - 原生数字输入框（年龄 / 身高 / 体重）

/// 视觉框 124×44 整块都是点击热区；文字右侧留 10pt 内边距，数字与光标的落位和原 SwiftUI TextField 保持一致。
/// 单击的光标落点由 `characterIndex(forTapX:)` 按点击 x 算出来（文字右对齐，按各字符前缀宽度从右往左量），
/// 这样不管点在数字行上还是框内偏上/偏下的空白处，一次点击都能把光标放到要点的那一位。
private final class InsetNumberTextField: UITextField {
    private let textInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 10)

    override func textRect(forBounds bounds: CGRect) -> CGRect { bounds.inset(by: textInsets) }
    override func editingRect(forBounds bounds: CGRect) -> CGRect { bounds.inset(by: textInsets) }
    override func placeholderRect(forBounds bounds: CGRect) -> CGRect { bounds.inset(by: textInsets) }

    /// 点击 x 对应的光标位置（0…文字长度）：找离点击点最近的那个字符边界。
    func characterIndex(forTapX x: CGFloat) -> Int {
        let string = text ?? ""
        let ns = string as NSString
        guard ns.length > 0 else { return 0 }
        let f = font ?? UIFont.systemFont(ofSize: 17)
        let rightEdge = textRect(forBounds: bounds).maxX
        var best = ns.length
        var bestDist = CGFloat.greatestFiniteMagnitude
        for i in 0...ns.length {
            let suffix = ns.substring(from: i) as NSString
            let width = suffix.size(withAttributes: [.font: f]).width
            let boundaryX = rightEdge - width
            let dist = abs(boundaryX - x)
            if dist < bestDist - 0.001 {
                bestDist = dist
                best = i
            }
        }
        return best
    }

    func placeCaret(at index: Int) {
        let clamped = min(max(index, 0), (text ?? "").count)
        if let pos = position(from: beginningOfDocument, offset: clamped) {
            selectedTextRange = textRange(from: pos, to: pos)
        }
    }
}

private struct NumberField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let keyboard: UIKeyboardType
    let identifier: String
    let isFocused: Bool
    let onFocus: () -> Void
    let onBlur: () -> Void
    let onDone: () -> Void
    let onTextChange: (String) -> Void

    /// 与原 `.font(.system(.headline, design: .rounded).weight(.bold)).monospacedDigit()` 一致
    private static let font: UIFont = {
        let base = UIFont.monospacedDigitSystemFont(ofSize: 17, weight: .bold)
        let descriptor = base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor
        return UIFontMetrics(forTextStyle: .headline).scaledFont(for: UIFont(descriptor: descriptor, size: 17))
    }()

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> InsetNumberTextField {
        let tf = InsetNumberTextField()
        tf.delegate = context.coordinator
        tf.textAlignment = .right
        tf.backgroundColor = .clear
        tf.borderStyle = .none
        tf.keyboardType = keyboard
        tf.font = Self.font
        tf.adjustsFontForContentSizeCategory = true
        tf.textColor = UIColor(red: 0xF5 / 255.0, green: 0xF3 / 255.0, blue: 0xFA / 255.0, alpha: 1)
        tf.tintColor = UIColor(red: 0xFD / 255.0, green: 0x43 / 255.0, blue: 0x3A / 255.0, alpha: 1)
        tf.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.white.withAlphaComponent(0.3)]
        )
        tf.accessibilityIdentifier = identifier
        tf.text = text
        tf.inputAccessoryView = context.coordinator.makeAccessoryBar()
        tf.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.cancelsTouchesInView = true
        tf.addGestureRecognizer(tap)
        return tf
    }

    func updateUIView(_ tf: InsetNumberTextField, context: Context) {
        context.coordinator.parent = self
        // 仅在外部（保存校正 / 页面同步）改写数值时才回写，避免打字过程中重置光标
        if tf.text != text { tf.text = text }
        if isFocused {
            if !tf.isFirstResponder { tf.becomeFirstResponder() }
        } else if tf.isFirstResponder {
            tf.resignFirstResponder()
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: NumberField

        init(_ parent: NumberField) { self.parent = parent }

        /// 键盘上方工具条：与原 SwiftUI `.toolbar(placement: .keyboard)` 一样的「完成」按钮
        func makeAccessoryBar() -> UIToolbar {
            let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
            let brandRed = UIColor(red: 0xFD / 255.0, green: 0x43 / 255.0, blue: 0x3A / 255.0, alpha: 1)
            let done = UIBarButtonItem(title: "完成", style: .plain, target: self, action: #selector(doneTapped))
            done.tintColor = brandRed
            done.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 17, weight: .semibold), .foregroundColor: brandRed], for: .normal)
            bar.items = [UIBarButtonItem(systemItem: .flexibleSpace), done]
            bar.tintColor = brandRed
            bar.sizeToFit()
            return bar
        }

        @objc func doneTapped() { parent.onDone() }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let tf = gesture.view as? InsetNumberTextField else { return }
            let index = tf.characterIndex(forTapX: gesture.location(in: tf).x)
            if !tf.isFirstResponder { tf.becomeFirstResponder() }
            tf.placeCaret(at: index)
        }

        @objc func textChanged(_ tf: UITextField) {
            let value = tf.text ?? ""
            if parent.text != value { parent.text = value }
            parent.onTextChange(value)
        }

        func textFieldDidBeginEditing(_ tf: UITextField) { parent.onFocus() }
        func textFieldDidEndEditing(_ tf: UITextField) { parent.onBlur() }
    }
}
