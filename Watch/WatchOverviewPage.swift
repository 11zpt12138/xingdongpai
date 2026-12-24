import SwiftUI

// MARK: - 今日训练记录模型

struct WatchWorkoutEntry: Identifiable {
    enum Kind {
        case strength(exerciseID: String)
        case cardio(kind: String)
    }

    let id: String
    let kind: Kind
    let title: String
    let subtitle: String
    let duration: Int
    let icon: String
    let date: Date

    /// 记录类型色：力量 / 有氧方式
    var tone: Color {
        switch kind {
        case .strength: return XDIcon.strength
        case .cardio(let k): return XDIcon.cardioKind(k)
        }
    }
}

// MARK: - 信息概览页：今日训练记录卡片 + 今日计划高亮卡（不再绘制日期与表盘时钟）

struct WatchOverviewPage: View {
    @EnvironmentObject private var data: DataStore
    @Binding var page: Int
    @AppStorage("watch.currentExerciseID") private var pickedID = ""
    @State private var showLock = false

    private var locked: Bool { !data.hasFullAccess }
    private var entries: [WatchWorkoutEntry] { Self.entries(from: data) }

    var body: some View {
        ZStack {
            WatchDarkBackground().ignoresSafeArea()

            ScrollView {
                VStack(spacing: 10) {
                    if locked { lockChip }

                    if entries.isEmpty {
                        emptyCard
                    } else {
                        ForEach(entries) { entry in
                            recordCard(entry)
                        }
                    }

                    planCard
                }
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 14)
            }
        }
        .trialLockAlert($showLock, detail: WatchLock.detail)
    }

    // MARK: - 卡片

    private var lockChip: some View {
        HStack(spacing: 4) {
            Image(systemName: "lock")
                .font(.system(size: 9, weight: XDIcon.weight))
            Text(TrialLock.message)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundColor(WatchTheme.accentHi)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(WatchTheme.accent.opacity(0.14)))
    }

    private var emptyCard: some View {
        VStack(spacing: 4) {
            Image(systemName: "list.bullet.rectangle")
                .xdIcon(XDIcon.strength, size: 20)
            Text("今天还没有训练记录")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("完成一次训练后会显示在这里")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(WatchTheme.sub)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .watchGlassCard(radius: 20)
    }

    private func recordCard(_ e: WatchWorkoutEntry) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: e.icon)
                        .xdIcon(e.tone, size: 12)
                    Text("\(e.title) \(Formatters.mmss(e.duration))")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                }
                Text(e.subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(WatchTheme.sub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            Spacer(minLength: 0)

            Button {
                replay(e)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: XDIcon.weight))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(WatchTheme.accent))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(WatchTileButtonStyle())
            .trialLockDimmed(locked)
            .accessibilityLabel(locked ? "重播训练，试用已结束，解锁后继续训练"
                                : (data.active == nil ? "重播 \(e.title)" : "继续 \(e.title)"))
        }
        .padding(.leading, 12)
        .padding(.trailing, 5)
        .padding(.vertical, 7)
        .watchGlassCard(radius: 20)
    }

    private var planCard: some View {
        let plan = data.todayPlan
        let first = plan.items.first.flatMap { ExerciseLibrary.byID($0.exerciseID) } ?? ExerciseLibrary.all[0]
        let title = data.active != nil ? "继续训练" : "体能训练"
        let sub = data.active != nil
            ? "当前训练进行中 · 点击回到控制页"
            : "今日计划 · \(plan.title)"

        let tone = data.active != nil
            ? XDIcon.strength
            : (first.category == "有氧" ? XDIcon.cardioKind(first.name) : XDIcon.bodyPart(first.group))

        return Button {
            startPlan(first)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: data.active != nil ? "figure.strengthtraining.functional" : WatchWorkout.icon(for: first))
                    .xdIcon(tone, size: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(sub)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(WatchTheme.sub)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .xdIcon(tone, size: 12)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 54)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [WatchTheme.redDeep, WatchTheme.accentDeep],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(WatchTheme.accent.opacity(0.40), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(WatchTileButtonStyle())
        .trialLockDimmed(locked)
        .accessibilityLabel(locked ? "今日训练，试用已结束，解锁后继续训练" : title)
    }

    // MARK: - 操作

    private func replay(_ e: WatchWorkoutEntry) {
        if locked {
            showLock = true
            return
        }
        if data.active != nil {
            goControl()
            return
        }
        switch e.kind {
        case .strength(let exID):
            data.startStrength(exerciseID: exID)
            pickedID = exID
        case .cardio(let kind):
            data.startCardio(kind: kind)
        }
        Haptics.success()
        goControl()
    }

    private func startPlan(_ first: Exercise) {
        if locked {
            showLock = true
            return
        }
        if data.active != nil {
            goControl()
            return
        }
        pickedID = first.id
        data.startStrength(exerciseID: first.id)
        Haptics.success()
        goControl()
    }

    private func goControl() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { page = WatchPage.control }
    }

    // MARK: - 今日记录聚合

    static func entries(from data: DataStore) -> [WatchWorkoutEntry] {
        let cal = Calendar.current
        var out: [WatchWorkoutEntry] = []

        let todaySets = data.sets.filter { cal.isDateInToday($0.date) }.sorted { $0.date < $1.date }
        var batch: [WorkoutSet] = []

        func flush() {
            guard let first = batch.first, let last = batch.last else { return }
            let dur = max(1, Int(last.date.timeIntervalSince(first.date)))
            let kcal = batch.reduce(0) { $0 + $1.kcal }
            let exID = first.exerciseID
            let kcalText = kcal >= 1 ? " · \(Int(kcal.rounded())) kcal" : ""
            out.append(WatchWorkoutEntry(id: "s-\(first.id.uuidString)",
                                         kind: .strength(exerciseID: exID),
                                         title: "体能训练",
                                         subtitle: "力量 · \(batch.count) 组\(kcalText)",
                                         duration: dur,
                                         icon: "figure.strengthtraining.functional",
                                         date: last.date))
            batch = []
        }

        for s in todaySets {
            if let last = batch.last, s.date.timeIntervalSince(last.date) > 30 * 60 { flush() }
            batch.append(s)
        }
        flush()

        for c in data.cardio where cal.isDateInToday(c.date) {
            let km = c.distanceKM > 0 ? String(format: " · %.2f km", c.distanceKM) : ""
            let kcal = c.kcal >= 1 ? " · \(Int(c.kcal.rounded())) kcal" : ""
            out.append(WatchWorkoutEntry(id: "c-\(c.id.uuidString)",
                                         kind: .cardio(kind: c.kind),
                                         title: "体能训练",
                                         subtitle: "\(c.kind)\(km)\(kcal)",
                                         duration: max(1, c.seconds),
                                         icon: WatchWorkout.cardioIcon(c.kind),
                                         date: c.date))
        }
        return out.sorted { $0.date > $1.date }
    }
}
