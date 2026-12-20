import SwiftUI

/// 自定义每周训练计划：周一到周日，每天可命名、加动作、调组数/次数
/// 保存后写进 DataStore 并同步到手表；手机与手表「开始训练」优先读今日计划。
struct MyPlanView: View {
    @EnvironmentObject var data: DataStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft: MyPlan
    @State private var expandedDay: Int
    @State private var pickingDay: Int? = nil
    @State private var showPicker = false
    @State private var pickerQuery = ""

    init() {
        // 用当前存档初始化草稿（在 init 里读不到 @EnvironmentObject，交由 onAppear 兜底）
        _draft = State(initialValue: MyPlan())
        _expandedDay = State(initialValue: MyPlan.dayIndex())
    }

    private var todayIndex: Int { MyPlan.dayIndex() }

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        toggleCard
                        Text("按你自己的节奏安排周一到周日。每天可命名、添加动作，并调整组数与次数；留空即为休息日。")
                            .font(.caption).foregroundColor(.xdSub)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        ForEach(0..<7, id: \.self) { i in
                            daySection(i)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("我的每周计划")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }.foregroundColor(.xdSub).buttonStyle(PressablePlainStyle())
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }.foregroundColor(.xdRed).fontWeight(.semibold).buttonStyle(PressablePlainStyle())
                }
            }
            .sheet(isPresented: $showPicker) { exercisePicker }
            .onAppear { draft = data.myPlan }
        }
    }

    private func save() {
        data.savePlan(draft)
        dismiss()
    }

    // MARK: - 启用开关

    private var toggleCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("使用我的计划").font(.headline).foregroundColor(.xdText)
                Text("打开后，今日推荐与手表开始训练都会按这里的安排走")
                    .font(.caption).foregroundColor(.xdSub)
            }
            Spacer()
            Toggle("", isOn: $draft.on)
                .labelsHidden()
                .tint(.xdRed)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
    }

    // MARK: - 某一天

    private func daySection(_ i: Int) -> some View {
        let day = draft.days[i]
        let isOpen = expandedDay == i
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation { expandedDay = isOpen ? -1 : i }
            } label: {
                HStack(spacing: 10) {
                    Text(MYPLAN_DOW[i])
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(i == todayIndex ? .xdRed : .xdText)
                        .frame(width: 34, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(day.items.isEmpty ? "休息日" : (day.title.isEmpty ? "训练日" : day.title))
                            .font(.subheadline).foregroundColor(.xdText).lineLimit(1)
                        if !day.items.isEmpty {
                            Text(day.items.map { "\($0.sets)×\($0.reps)" }.joined(separator: " · "))
                                .font(.caption2).foregroundColor(.xdSub).lineLimit(1)
                        }
                    }
                    Spacer()
                    if !day.items.isEmpty {
                        Text("\(day.items.count) 个动作").font(.caption2).foregroundColor(.xdSub)
                    }
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.caption).foregroundColor(.xdSub)
                }
                .padding(12)
            }
            .buttonStyle(PressablePlainStyle())

            if isOpen {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("这天叫什么（选填，如「胸 + 三头」）", text: bindingTitle(for: i))
                        .textFieldStyle(.roundedBorder)
                        .foregroundColor(.xdText)

                    ForEach(day.items.indices, id: \.self) { idx in
                        itemRow(i, idx)
                    }

                    HStack(spacing: 10) {
                        Button {
                            pickingDay = i
                            pickerQuery = ""
                            showPicker = true
                        } label: {
                            Label("添加动作", systemImage: "plus.circle.fill")
                                .font(.subheadline)
                        }
                        .buttonStyle(JellyButtonStyle(tint: .xdCard2))

                        if !day.items.isEmpty {
                            Button(role: .destructive) {
                                draft.days[i].items = []
                                draft.days[i].title = ""
                            } label: {
                                Label("清空", systemImage: "trash")
                                    .font(.subheadline)
                            }
                            .buttonStyle(PressablePlainStyle())
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.xdCard2))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(
            i == todayIndex ? Color.xdRed.opacity(0.5) : Color.clear, lineWidth: 1))
    }

    private func itemRow(_ dayIdx: Int, _ idx: Int) -> some View {
        let item = draft.days[dayIdx].items[idx]
        let ex = ExerciseLibrary.byID(item.exerciseID)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(ex?.name ?? item.exerciseID).font(.subheadline).foregroundColor(.xdText)
                Spacer()
                Button {
                    draft.days[dayIdx].items.remove(at: idx)
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.xdSub)
                }
                .buttonStyle(PressablePlainStyle())
            }
            HStack(spacing: 14) {
                stepper(label: "组数", value: bindingSets(dayIdx, idx), range: 1...20)
                stepper(label: "次数", value: bindingReps(dayIdx, idx), range: 1...60)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.xdCard))
    }

    private func stepper(label: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.caption2).foregroundColor(.xdSub)
            Button { if value.wrappedValue > range.lowerBound { value.wrappedValue -= 1 } } label: {
                Image(systemName: "minus.circle").foregroundColor(.xdSub)
            }
            .buttonStyle(PressablePlainStyle())
            Text("\(value.wrappedValue)").font(.subheadline.monospacedDigit()).foregroundColor(.xdText)
                .frame(minWidth: 24)
            Button { if value.wrappedValue < range.upperBound { value.wrappedValue += 1 } } label: {
                Image(systemName: "plus.circle").foregroundColor(.xdRed)
            }
            .buttonStyle(PressablePlainStyle())
        }
    }

    // MARK: - 动作选择

    private var exercisePicker: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                List {
                    let q = pickerQuery.trimmingCharacters(in: .whitespaces)
                    ForEach(ExerciseLibrary.all.filter { ex in
                        q.isEmpty || ex.name.localizedCaseInsensitiveContains(q) ||
                        ex.target.localizedCaseInsensitiveContains(q) ||
                        ex.equipment.localizedCaseInsensitiveContains(q)
                    }) { ex in
                        Button {
                            if let d = pickingDay {
                                if draft.days[d].items.count >= 10 {
                                    // 每天最多 10 个
                                } else if !draft.days[d].items.contains(where: { $0.exerciseID == ex.id }) {
                                    draft.days[d].items.append(PlanItem(exerciseID: ex.id, sets: 3, reps: 10))
                                }
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(ex.name).foregroundColor(.xdText)
                                    Text("\(ex.target) · \(ex.equipment)").font(.caption).foregroundColor(.xdSub)
                                }
                                Spacer()
                                Image(systemName: "plus").foregroundColor(.xdRed)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("添加动作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showPicker = false }.foregroundColor(.xdRed).buttonStyle(PressablePlainStyle())
                }
            }
            .searchable(text: $pickerQuery, prompt: "搜索动作 / 部位 / 器械")
        }
    }

    // MARK: - Bindings

    private func bindingTitle(for i: Int) -> Binding<String> {
        Binding(get: { draft.days[i].title }, set: { draft.days[i].title = $0 })
    }
    private func bindingSets(_ d: Int, _ idx: Int) -> Binding<Int> {
        Binding(get: { draft.days[d].items[idx].sets }, set: { draft.days[d].items[idx].sets = $0 })
    }
    private func bindingReps(_ d: Int, _ idx: Int) -> Binding<Int> {
        Binding(get: { draft.days[d].items[idx].reps }, set: { draft.days[d].items[idx].reps = $0 })
    }
}
