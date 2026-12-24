import SwiftUI

/// 自定义每周训练计划：周一到周日，每天可命名、加动作、直接输入组数/次数
/// 保存后写进 DataStore 并同步到手表；手机与手表「开始训练」优先读今日计划。
struct MyPlanView: View {
    @EnvironmentObject var data: DataStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft: MyPlan
    @State private var expandedDay: Int
    @State private var pickingDay: Int? = nil
    @State private var showPicker = false
    @State private var pickerQuery = ""
    @State private var pickerGroup = "全部"
    @State private var appliedTemplate: PlanTemplate?
    @FocusState private var keyboardUp: Bool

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
                    // 用 LazyVStack：展开/收起某一天时只重算可见区域，滑动与点击更跟手
                    LazyVStack(spacing: 14) {
                        templateCard
                        toggleCard
                        Text("按你自己的节奏安排周一到周日。每天可命名、添加动作，并直接点数字输入组数与次数；留空即为休息日。")
                            .font(.caption).foregroundColor(.xdSub)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        ForEach(0..<7, id: \.self) { i in
                            daySection(i)
                        }
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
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
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { keyboardUp = false }
                        .fontWeight(.semibold)
                        .foregroundColor(.xdRed)
                }
            }
            .sheet(isPresented: $showPicker) { exercisePicker }
            .onAppear { draft = data.myPlan }
        }
    }

    private func save() {
        keyboardUp = false
        data.savePlan(draft)
        dismiss()
    }

    // MARK: - 热门分化模板

    private var templateCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "square.grid.2x2.fill").foregroundColor(.xdRed)
                Text("热门分化模板").font(.headline).foregroundColor(.xdText)
                Spacer()
                Text("一键套用").font(.caption2).foregroundColor(.xdSub)
            }
            Text("模板按 2026 年 ACSM 立场声明与最新荟萃分析设计：每肌群每周 10–20 组、力量目标每周 ≥2 次；套用后仍可逐天改动作、组数和次数，点右上角「保存」才生效。")
                .font(.caption).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(PlanTemplate.allCases) { t in
                        Button {
                            applyTemplate(t)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    Text(t.badge)
                                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                                        .foregroundColor(XDLevel.l4)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(Color.xdRed.opacity(0.85)))
                                    Spacer(minLength: 0)
                                    Text(t.frequencyTag)
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .foregroundColor(.xdAmber)
                                        .lineLimit(1)
                                }
                                Text(t.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(.xdText)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text(t.subtitle)
                                    .font(.caption2)
                                    .foregroundColor(.xdSub)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(11)
                            .frame(width: 168, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 14).fill(XDLevel.l1))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(XDLevel.l3, lineWidth: 1)
                            )
                        }
                        .buttonStyle(PressablePlainStyle())
                    }
                }
                .padding(.vertical, 1)
            }

            if let t = appliedTemplate {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.seal").foregroundColor(XDIcon.warmup)
                        Text("已填入「\(t.title)」，点右上角「保存」后生效")
                            .font(.caption.weight(.bold)).foregroundColor(.xdText)
                    }
                    Text("依据：\(t.evidenceLine)")
                        .font(.caption2).foregroundColor(.xdSub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(XDLevel.l2))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(XDLevel.l3, lineWidth: 1))
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(XDLevel.l1))
    }

    private func applyTemplate(_ t: PlanTemplate) {
        keyboardUp = false
        let days = t.makeDays()
        draft = MyPlan(on: true, days: days)
        appliedTemplate = t
        // 今天正好是休息日时，展开模板里第一个训练日，方便马上看到动作安排
        if days[todayIndex].items.isEmpty {
            expandedDay = days.firstIndex { !$0.items.isEmpty } ?? todayIndex
        } else {
            expandedDay = todayIndex
        }
        Haptics.success()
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
        .background(RoundedRectangle(cornerRadius: 18).fill(XDLevel.l1))
    }

    // MARK: - 某一天

    private func daySection(_ i: Int) -> some View {
        let day = draft.days[i]
        let isOpen = expandedDay == i
        return VStack(alignment: .leading, spacing: 0) {
            // 整行都是点击热区；不做整块布局动画，点开/收起即时响应
            Button {
                expandedDay = isOpen ? -1 : i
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
                    Spacer(minLength: 6)
                    if !day.items.isEmpty {
                        Text("\(day.items.count) 个动作").font(.caption2).foregroundColor(.xdSub)
                    }
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold)).foregroundColor(.xdSub)
                        .frame(width: 24, height: 24)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressablePlainStyle())

            if isOpen {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("这天叫什么（选填，如「胸 + 三头」）", text: bindingTitle(for: i))
                        .textFieldStyle(.roundedBorder)
                        .foregroundColor(.xdText)
                        .focused($keyboardUp)

                    ForEach(day.items.indices, id: \.self) { idx in
                        itemRow(i, idx)
                    }

                    HStack(spacing: 10) {
                        Button {
                            keyboardUp = false
                            pickingDay = i
                            pickerQuery = ""
                            pickerGroup = "全部"
                            showPicker = true
                        } label: {
                            Label("添加动作", systemImage: "plus.circle.fill")
                                .font(.subheadline)
                        }
                        .buttonStyle(JellyButtonStyle(tint: XDLevel.l2))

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
        .background(RoundedRectangle(cornerRadius: 16).fill(XDLevel.l1))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(
            i == todayIndex ? XDLevel.l3 : Color.clear, lineWidth: 1))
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
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.xdSub)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(PressablePlainStyle())
            }
            HStack(spacing: 16) {
                intField(label: "组数", value: bindingSets(dayIdx, idx), range: 1...20)
                intField(label: "次数", value: bindingReps(dayIdx, idx), range: 1...60)
                Spacer(minLength: 0)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(XDLevel.l1))
    }

    /// 组数 / 次数：中间数字可直接点开键盘输入，两侧保留 − / + 微调
    private func intField(label: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack(spacing: 5) {
            Text(label).font(.caption2).foregroundColor(.xdSub)
            Button {
                value.wrappedValue = max(range.lowerBound, value.wrappedValue - 1)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.xdSub)
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel("\(label)减一")

            TextField("", value: clamped(value, range), format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundColor(.xdText)
                .tint(.xdRed)
                .frame(width: 36)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 8).fill(XDLevel.l1))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(XDLevel.l3, lineWidth: 1))
                .focused($keyboardUp)

            Button {
                value.wrappedValue = min(range.upperBound, value.wrappedValue + 1)
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.xdRed)
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel("\(label)加一")
        }
    }

    // MARK: - 动作选择

    private var exercisePicker: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    // 部位导航：先选部位再看动作，也可以配合搜索
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ExerciseLibrary.bodyParts, id: \.self) { g in
                                Button {
                                    pickerGroup = g
                                    Haptics.tap()
                                } label: {
                                    Text(g == "全部" ? "全部 \(ExerciseLibrary.all.count)" : "\(g) \(ExerciseLibrary.inGroup(g).count)")
                                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                                        .foregroundColor(pickerGroup == g ? .xdText : .xdSub)
                                        .padding(.horizontal, 13)
                                        .frame(height: 34)
                                        .background(Capsule().fill(pickerGroup == g ? Color.xdRed.opacity(0.88) : XDLevel.l2))
                                        .overlay(Capsule().stroke(pickerGroup == g ? Color.clear : XDLevel.l3, lineWidth: 1))
                                }
                                .buttonStyle(PressablePlainStyle())
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                    }
                    List {
                        let q = pickerQuery.trimmingCharacters(in: .whitespaces)
                        let list = ExerciseLibrary.inGroup(pickerGroup).filter { ex in
                            q.isEmpty || ex.name.localizedCaseInsensitiveContains(q) ||
                            ex.group.localizedCaseInsensitiveContains(q) ||
                            ex.target.localizedCaseInsensitiveContains(q) ||
                            ex.equipment.localizedCaseInsensitiveContains(q)
                        }
                        if list.isEmpty {
                            Text("这个部位下没有匹配的动作，换个部位或关键词试试")
                                .font(.subheadline).foregroundColor(.xdSub)
                                .listRowBackground(Color.clear)
                        }
                        ForEach(list) { ex in
                            Button {
                                addExercise(ex)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(ex.name).foregroundColor(isAdded(ex) ? .xdSub : .xdText)
                                        Text("\(ex.group) · \(ex.target) · \(ex.equipment)").font(.caption).foregroundColor(.xdSub).lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: isAdded(ex) ? "checkmark.circle.fill" : "plus")
                                        .foregroundColor(isAdded(ex) ? .xdSub : .xdRed)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressablePlainStyle())
                            .listRowBackground(XDLevel.l1)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle(pickerGroup == "全部" ? "添加动作" : "添加动作 · \(pickerGroup)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showPicker = false }.foregroundColor(.xdRed).buttonStyle(PressablePlainStyle())
                }
            }
            .searchable(text: $pickerQuery, prompt: "搜索动作 / 部位 / 器械")
        }
    }

    private func isAdded(_ ex: Exercise) -> Bool {
        guard let d = pickingDay, draft.days.indices.contains(d) else { return false }
        return draft.days[d].items.contains { $0.exerciseID == ex.id }
    }

    private func addExercise(_ ex: Exercise) {
        guard let d = pickingDay, draft.days.indices.contains(d) else { return }
        guard draft.days[d].items.count < 10 else { return }
        guard !draft.days[d].items.contains(where: { $0.exerciseID == ex.id }) else { return }
        draft.days[d].items.append(PlanItem(exerciseID: ex.id, sets: 3, reps: 10))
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
    private func clamped(_ base: Binding<Int>, _ range: ClosedRange<Int>) -> Binding<Int> {
        Binding(get: { base.wrappedValue },
                set: { base.wrappedValue = min(max($0, range.lowerBound), range.upperBound) })
    }
}
