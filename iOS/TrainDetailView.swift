import SwiftUI
import UIKit

/// 动作详情页：动作要点 + 呼吸引导（本页直接全屏弹出）
/// 每组次数 / 重量可直接点数字输入；底部固定操作栏显示「本次已完成 X 组」，加组即时反馈，点「完成」记录并返回健身记录主页。
struct TrainDetailView: View {
    let exercise: Exercise

    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    @Environment(\.dismiss) private var dismiss

    @State private var reps = 10
    @State private var weight: Double = 20
    @State private var repsText = "10"
    @State private var weightText = "20"
    @State private var showBreath = false
    @State private var breathMode: BreathMode = .strength
    @State private var showPaywall = false
    /// 加组时让计数弹一下，给出明确视觉反馈
    @State private var bump = false

    private enum Field: Hashable { case reps, weight }
    @FocusState private var focused: Field?

    private var cues: [String] { exercise.cueList }

    /// 本次训练（当前进行中的力量训练）已完成的总组数
    private var totalSets: Int { data.active?.setsDone ?? 0 }

    /// 本动作在本次训练中最近记录的一组
    private var lastSetForExercise: WorkoutSet? {
        guard let a = data.active, a.mode == "strength" else { return nil }
        return data.sets.last { $0.exerciseID == exercise.id && $0.date >= a.startedAt.addingTimeInterval(-1) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        cueCard
                        breathButton
                        numberEditor
                        infoRow
                        Color.clear.frame(height: 4)
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    bottomBar
                }
                .sheet(isPresented: $showPaywall) { PaywallView() }
            }
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button {
                        commitInput()
                        focused = nil
                    } label: {
                        Label("收起键盘", systemImage: "keyboard.chevron.compact.down")
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(.xdRed)
                }
            }
            .fullScreenCover(isPresented: $showBreath) {
                BreathSheetView(mode: breathMode)
            }
        }
        .onAppear {
            // 同一动作的进行中训练不重复清零；切换动作时保留本次训练已做组数
            if data.active?.mode == "strength", data.active?.exerciseID == exercise.id { return }
            data.startStrength(exerciseID: exercise.id)
        }
        .onChange(of: focused) { old, new in
            if old == .reps, new != .reps { commitReps() }
            if old == .weight, new != .weight { commitWeight() }
        }
    }

    // MARK: - 动作要点卡（替代火柴人）：文字为主体，黑红玻璃质感

    private var cueCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark.seal.fill")
                Text("动作要点")
                Text("· \(exercise.name)")
                    .foregroundColor(.xdSub)
                Spacer()
                Text(exercise.equipment)
                    .font(.caption2)
                    .foregroundColor(.xdAmber)
            }
            .font(.system(.headline, design: .rounded).weight(.heavy))
            .foregroundColor(.xdRedLite)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(cues.prefix(4).enumerated()), id: \.offset) { i, c in
                    HStack(alignment: .top, spacing: 8) {
                        Text("0\(i + 1)")
                            .font(.system(.caption2, design: .rounded).weight(.heavy))
                            .foregroundColor(.xdRed)
                            .padding(.top, 1)
                        Text(c)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundColor(.xdText)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [Color.xdRed.opacity(0.14), Color.xdCard],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.xdRed.opacity(0.20), lineWidth: 1)
        )
    }

    // MARK: - 呼吸引导（本页直接弹出，立即出现）

    private var breathButton: some View {
        Button {
            focused = nil
            if data.hasFullAccess {
                breathMode = exercise.category == "有氧" ? .cardio : .strength
                showBreath = true
            } else {
                showPaywall = true
            }
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text("呼吸引导").font(.headline)
                    Text(exercise.breath).font(.caption).foregroundColor(.xdText.opacity(0.8))
                }
                Spacer()
                Image(systemName: data.hasFullAccess ? "wind" : "lock.fill")
            }
            .padding(.horizontal, 16)
        }
        .buttonStyle(JellyButtonStyle(tint: .xdBlue))
    }

    // MARK: - 每组次数 / 重量：可直接点数字输入

    private var numberEditor: some View {
        VStack(spacing: 12) {
            numberRow(title: "每组次数",
                      text: $repsText,
                      unit: "次",
                      field: .reps,
                      keyboard: .numberPad,
                      onMinus: { stepReps(-1) },
                      onPlus: { stepReps(1) })

            Divider().background(Color.white.opacity(0.08))

            numberRow(title: "重量",
                      text: $weightText,
                      unit: "kg",
                      field: .weight,
                      keyboard: .decimalPad,
                      onMinus: { stepWeight(-2.5) },
                      onPlus: { stepWeight(2.5) })

            Text("点数字即可直接输入，也可以用两侧 − / + 微调")
                .font(.caption2)
                .foregroundColor(.xdSub)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard2))
        .onChange(of: repsText) { _, v in
            if let n = Int(v.trimmingCharacters(in: .whitespaces)), n >= 1, n <= 50 { reps = n }
        }
        .onChange(of: weightText) { _, v in
            let cleaned = v.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
            if let d = Double(cleaned), d >= 0, d <= 300 { weight = d }
        }
    }

    private func numberRow(title: String, text: Binding<String>, unit: String,
                           field: Field, keyboard: UIKeyboardType,
                           onMinus: @escaping () -> Void, onPlus: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.xdText)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button(action: onMinus) {
                Image(systemName: "minus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.xdText)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.xdCard))
                    .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 1))
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel("\(title)减一")

            TextField("", text: text)
                .keyboardType(keyboard)
                .multilineTextAlignment(.center)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.xdText)
                .tint(.xdRed)
                .frame(width: 66)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.xdCard))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(focused == field ? Color.xdRed.opacity(0.85) : Color.white.opacity(0.10),
                                lineWidth: focused == field ? 1.6 : 1)
                )
                .focused($focused, equals: field)

            Text(unit)
                .font(.caption.weight(.semibold))
                .foregroundColor(.xdSub)
                .frame(width: 20, alignment: .leading)

            Button(action: onPlus) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.xdText)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.xdCard))
                    .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 1))
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel("\(title)加一")
        }
    }

    // MARK: - 底部固定操作栏：总组数 + 加组 + 完成

    private var bottomBar: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("本次训练已完成")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.xdSub)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(totalSets)")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(bump ? .xdRed : .xdText)
                        .scaleEffect(bump ? 1.22 : 1)
                        .contentTransition(.numericText(value: Double(totalSets)))
                        .animation(.spring(response: 0.28, dampingFraction: 0.55), value: totalSets)
                    Text("组")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.xdSub)
                }

                Spacer(minLength: 8)

                if let last = lastSetForExercise {
                    Text("本动作：\(last.reps) 次 × \(fmtWeight(last.weight)) kg")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.xdAmber)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else {
                    Text("点「+1 组」记录")
                        .font(.caption)
                        .foregroundColor(.xdSub)
                }
            }

            HStack(spacing: 12) {
                Button {
                    addSet()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                        Text("+1 组")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(JellyButtonStyle())
                .accessibilityLabel("记录一组")

                Button {
                    finishWorkout()
                } label: {
                    Text("完成")
                        .frame(width: 84)
                }
                .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                .accessibilityLabel("完成训练并返回健身记录")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(
            Color.xdCard2
                .overlay(alignment: .top) {
                    Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
                }
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private var infoRow: some View {
        HStack {
            Label("实时心率 \(health.heartRate > 0 ? "\(health.heartRate)" : "--")", systemImage: "heart.fill")
            Spacer()
            Label("目标 \(exercise.target)", systemImage: "target")
        }
        .font(.caption)
        .foregroundColor(.xdSub)
    }

    // MARK: - 加组 / 完成

    private func addSet() {
        commitInput()
        focused = nil
        if data.active == nil || data.active?.mode != "strength" {
            data.startStrength(exerciseID: exercise.id)
        }
        let r = reps
        let w = weight
        data.addSet(exerciseID: exercise.id, reps: r, weight: w)
        Haptics.success()
        // 计数弹一下
        withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) { bump = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            withAnimation(.easeOut(duration: 0.25)) { bump = false }
        }
    }

    private func finishWorkout() {
        commitInput()
        focused = nil
        data.finishSession()
        Haptics.success()
        dismiss()
    }

    // MARK: - 输入值提交与微调

    private func commitInput() {
        commitReps()
        commitWeight()
    }

    private func commitReps() {
        let r = min(max(Int(repsText.trimmingCharacters(in: .whitespaces)) ?? reps, 1), 50)
        reps = r
        repsText = "\(r)"
    }

    private func commitWeight() {
        let cleaned = weightText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let w = min(max(Double(cleaned) ?? weight, 0), 300)
        weight = (w * 10).rounded() / 10
        weightText = fmtWeight(weight)
    }

    private func stepReps(_ delta: Int) {
        let base = min(max(Int(repsText.trimmingCharacters(in: .whitespaces)) ?? reps, 1), 50)
        let v = min(max(base + delta, 1), 50)
        reps = v
        repsText = "\(v)"
    }

    private func stepWeight(_ delta: Double) {
        let cleaned = weightText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let base = min(max(Double(cleaned) ?? weight, 0), 300)
        let v = min(max(base + delta, 0), 300)
        weight = (v * 10).rounded() / 10
        weightText = fmtWeight(weight)
    }

    private func fmtWeight(_ v: Double) -> String {
        v == v.rounded() ? String(format: "%.0f", v) : String(format: "%.1f", v)
    }
}
