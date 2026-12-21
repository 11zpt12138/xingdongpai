import SwiftUI

struct TrainingView: View {
    @EnvironmentObject var data: DataStore
    @EnvironmentObject var health: HealthKitManager
    @EnvironmentObject var sync: WatchSync

    @State private var query = ""
    @State private var group = "全部"
    @State private var selected: Exercise?
    @State private var showCardio = false
    @State private var cardioKind = "跑步"

    private var filtered: [Exercise] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = ExerciseLibrary.inGroup(group)
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.name.localizedCaseInsensitiveContains(q) ||
            $0.group.localizedCaseInsensitiveContains(q) ||
            $0.target.localizedCaseInsensitiveContains(q) ||
            $0.equipment.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        heartStrip
                        searchBox
                        groupChips

                        if let active = data.active {
                            activeCard(active)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(group == "全部" ? "动作库" : "动作库 · \(group)")
                                    .font(.title3.bold()).foregroundColor(.xdText)
                                Spacer()
                                Text("共 \(filtered.count) 个动作")
                                    .font(.caption).foregroundColor(.xdSub)
                            }
                            if filtered.isEmpty {
                                Text("没有找到匹配的动作，换个关键词或部位试试。")
                                    .font(.subheadline).foregroundColor(.xdSub)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 12)
                            }
                            LazyVStack(spacing: 10) {
                            ForEach(filtered) { ex in
                                Button { selected = ex } label: {
                                    HStack(spacing: 12) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 14).fill(Color.xdRed.opacity(0.16))
                                            Image(systemName: ex.category == "有氧" ? "figure.run" : "dumbbell.fill")
                                                .foregroundColor(.xdRed)
                                        }
                                        .frame(width: 42, height: 42)

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(ex.name).font(.headline).foregroundColor(.xdText)
                                            Text(ex.target).font(.caption).foregroundColor(.xdSub)
                                        }
                                        Spacer()
                                        Text(ex.equipment).font(.caption).foregroundColor(.xdAmber)
                                    }
                                    .padding(12)
                                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.xdCard))
                                }
                                .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                            }
                            }
                        }

                        cardioSection
                    }
                    .padding()
                }
                .fullScreenCover(isPresented: $showCardio) {
                    CardioSessionView(kind: cardioKind)
                }
            }
            .navigationTitle("健身记录")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(sync.isWatchConnected ? Color.green : Color.xdSub)
                            .frame(width: 7, height: 7)
                        Text(sync.isWatchConnected ? "已连接 Apple Watch" : "未连接 Apple Watch")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(sync.isWatchConnected ? .xdText : .xdSub)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            // 只保留一个 sheet 入口：点动作立即弹出详情；呼吸引导由详情页自己全屏弹出
            .sheet(item: $selected) { ex in
                TrainDetailView(exercise: ex)
            }
        }
    }

    private var heartStrip: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("实时心率").font(.caption).foregroundColor(.xdSub)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(health.heartRate)").font(.system(size: 34, weight: .bold, design: .rounded)).foregroundColor(.xdText)
                    Text("bpm").font(.caption).foregroundColor(.xdSub)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("心率区间").font(.caption).foregroundColor(.xdSub)
                Text("Zone \(health.hrZone())").font(.headline).foregroundColor(XDTheme.zoneColor(health.hrZone()))
            }
            Divider().frame(height: 36)
            VStack(alignment: .trailing, spacing: 2) {
                Text("今日热量").font(.caption).foregroundColor(.xdSub)
                Text(Formatters.kcal(health.activeEnergy)).font(.headline).foregroundColor(.xdAmber)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
    }

    private var searchBox: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundColor(.xdSub)
            TextField("搜索 \(ExerciseLibrary.all.count) 个动作 / 部位 / 器械", text: $query)
                .foregroundColor(.xdText)
                .textFieldStyle(.plain)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.xdSub)
                }
                .buttonStyle(PressablePlainStyle())
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.xdCard2))
    }

    private var groupChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ExerciseLibrary.bodyParts, id: \.self) { g in
                    Button {
                        group = g
                        Haptics.tap()
                    } label: {
                        Text(g == "全部" ? "全部 \(ExerciseLibrary.all.count)" : g)
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundColor(group == g ? .xdText : .xdSub)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(group == g ? Color.xdRed.opacity(0.88) : Color.xdCard2)
                            )
                            .overlay(
                                Capsule().stroke(group == g ? Color.clear : Color.white.opacity(0.08), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PressablePlainStyle())
                }
            }
            .padding(.vertical, 1)
        }
    }

    @ViewBuilder
    private func activeCard(_ a: ActiveSession) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // 点「力量进行中 / 有氧进行中」可直接回到对应训练项目或全屏页
            Button {
                if a.mode == "cardio" {
                    cardioKind = a.cardioKind ?? "跑步"
                    showCardio = true
                } else {
                    openStrength(a)
                }
            } label: {
                HStack {
                    Text(a.mode == "cardio" ? "有氧进行中" : "力量进行中")
                        .font(.headline).foregroundColor(.xdText)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.xdSub)
                    Spacer()
                    Text(Formatters.minutes(Date().timeIntervalSince(a.startedAt)))
                        .font(.caption).foregroundColor(.xdSub)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressablePlainStyle())
            .accessibilityLabel(a.mode == "cardio" ? "有氧进行中，点按继续查看" : "力量进行中，点按进入当前动作")
            if a.mode == "cardio" {
                let kind = a.cardioKind ?? "跑步"
                Text("\(kind) · \(Formatters.km(a.distanceKM)) · \(Formatters.kcal(a.kcal))")
                    .font(.subheadline).foregroundColor(.xdAmber)
                HStack(spacing: 10) {
                    Button {
                        cardioKind = kind
                        showCardio = true
                    } label: {
                        Label("继续查看", systemImage: "arrow.up.left.and.arrow.down.right")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdBlue))

                    Button {
                        finishCardio(kind: kind, startedAt: a.startedAt)
                        Haptics.success()
                    } label: {
                        Text("结束并记录")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle())
                }
            } else {
                let activeEx = a.exerciseID.flatMap { ExerciseLibrary.byID($0) }
                Text("\(activeEx?.name ?? "当前动作") · 已完成 \(a.setsDone) 组 · \(Formatters.kcal(a.kcal))")
                    .font(.subheadline).foregroundColor(.xdAmber)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                HStack(spacing: 10) {
                    Button {
                        openStrength(a)
                    } label: {
                        Label("继续训练", systemImage: "arrow.up.left.and.arrow.down.right")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdBlue))

                    Button("结束训练") { data.finishSession() }
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdRed.opacity(0.14)))
    }

    /// 进入进行中的力量训练：打开当前动作详情页（保留本次训练已做组数）
    private func openStrength(_ a: ActiveSession) {
        let ex = a.exerciseID.flatMap { ExerciseLibrary.byID($0) }
            ?? data.myPlan.todayItems().first.flatMap { ExerciseLibrary.byID($0.exerciseID) }
            ?? ExerciseLibrary.all.first
        selected = ex
    }

    private var cardioSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("有氧训练").font(.title3.bold()).foregroundColor(.xdText)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(["跑步", "爬坡走", "单车", "划船机"], id: \.self) { kind in
                    Button {
                        // 点击后立即开始并打开「有氧进行中」全屏页
                        cardioKind = kind
                        data.startCardio(kind: kind)
                        showCardio = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: cardioIcon(kind))
                            Text(kind)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdBlue))
                }
            }
        }
    }

    private func cardioIcon(_ kind: String) -> String {
        switch kind {
        case "跑步": return "figure.run"
        case "爬坡走": return "figure.hiking"
        case "单车": return "figure.outdoor.cycle"
        case "划船机": return "figure.rower"
        default: return "figure.mixed.cardio"
        }
    }

    private func finishCardio(kind: String, startedAt: Date) {
        guard data.active?.mode == "cardio" else { return }
        let elapsed = max(0, Date().timeIntervalSince(startedAt))
        let m = CardioEstimator.metrics(kind: kind, seconds: elapsed, weightKG: data.profile.weight)
        data.updateCardio(distanceKM: m.distanceKM, kcal: m.kcal, avgHR: health.heartRate)
        _ = data.finishCardio()
    }
}
