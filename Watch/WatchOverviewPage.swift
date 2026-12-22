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
}

// MARK: - 信息概览页（图 3）：日期 + 圆形数码表盘（刻度环）+ 今日训练记录 + 黄色高亮计划卡

struct WatchOverviewPage: View {
    @EnvironmentObject private var data: DataStore
    @Binding var page: Int
    @AppStorage("watch.currentExerciseID") private var pickedID = ""
    @State private var showLock = false

    private var locked: Bool { !data.hasFullAccess }
    private var entries: [WatchWorkoutEntry] { Self.entries(from: data) }

    var body: some View {
        GeometryReader { geo in
            let dial = min(86, max(66, geo.size.width * 0.42))

            ZStack {
                WatchDarkBackground().ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 9) {
                        // 顶部：左日期 + 右圆形表盘
                        HStack(alignment: .center, spacing: 6) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(Self.dateFormatter.string(from: Date()))
                                    .font(.system(size: 23, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                Text(Self.weekdayFormatter.string(from: Date()))
                                    .font(.system(size: 14, weight: .medium, design: .rounded))
                                    .foregroundColor(WatchTheme.sub)
                            }
                            Spacer(minLength: 2)
                            WatchDialView()
                                .frame(width: dial, height: dial)
                        }
                        .padding(.top, 2)

                        if locked {
                            HStack(spacing: 4) {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 9, weight: .bold))
                                Text(TrialLock.message)
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .foregroundColor(WatchTheme.yellow)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(WatchTheme.yellow.opacity(0.12)))
                        }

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
                    .padding(.bottom, 14)
                }
            }
        }
        .trialLockAlert($showLock, detail: WatchLock.detail)
    }

    // MARK: - 卡片

    private var emptyCard: some View {
        VStack(spacing: 4) {
            Image(systemName: "list.bullet.rectangle")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(WatchTheme.neon.opacity(0.9))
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
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(WatchTheme.neon)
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
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(.black)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(WatchTheme.neon))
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

        return Button {
            startPlan(first)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: data.active != nil ? "figure.strengthtraining.functional" : WatchWorkout.icon(for: first))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.black.opacity(0.85))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(.black)
                        .lineLimit(1)
                    Text(sub)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(.black.opacity(0.68))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundColor(.black.opacity(0.6))
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 54)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0xFFE066), Color(hex: 0xFFC93C), Color(hex: 0xF2A91E)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.28), lineWidth: 1)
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
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { page = 1 }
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

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "EEE"
        return f
    }()
}

// MARK: - 圆形数码表盘：外圈 60 刻度 + 中间大号时间

struct WatchDialView: View {
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                WatchDialTicks()
                WatchDialTime(fontSize: side * 0.275, horizontalPadding: side * 0.13)
            }
            .frame(width: side, height: side)
            .background(WatchDialBackground())
            .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 1))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct WatchDialBackground: View {
    var body: some View {
        ZStack {
            Circle().fill(.ultraThinMaterial)
            Circle().fill(Color.black.opacity(0.28))
        }
    }
}

private struct WatchDialTime: View {
    let fontSize: CGFloat
    let horizontalPadding: CGFloat

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            Text(Self.clockFormatter.string(from: ctx.date))
                .font(.system(size: fontSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, horizontalPadding)
        }
    }

    private static let clockFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()
}

private struct WatchDialTicks: View {
    var body: some View {
        Canvas { context, size in
            drawTicks(in: &context, size: size)
        }
    }

    private func drawTicks(in context: inout GraphicsContext, size: CGSize) {
        let cx = size.width / 2
        let cy = size.height / 2
        let r = min(size.width, size.height) / 2
        let ringRect = CGRect(x: cx - r + 1.2, y: cy - r + 1.2,
                              width: (r - 1.2) * 2, height: (r - 1.2) * 2)
        context.stroke(Path(ellipseIn: ringRect), with: .color(.white.opacity(0.16)), lineWidth: 1.2)

        for i in 0..<60 {
            let major = i % 5 == 0
            let rad = (Double(i) * 6.0 - 90.0) * Double.pi / 180.0
            let cosV = cos(rad)
            let sinV = sin(rad)
            let outer = r - 4.5
            let inner = r - (major ? 11.0 : 7.5)
            var p = Path()
            p.move(to: CGPoint(x: cx + cosV * inner, y: cy + sinV * inner))
            p.addLine(to: CGPoint(x: cx + cosV * outer, y: cy + sinV * outer))
            let color = major ? Color.white.opacity(0.82) : Color.white.opacity(0.28)
            let style = StrokeStyle(lineWidth: major ? 1.6 : 0.9, lineCap: .round)
            context.stroke(p, with: .color(color), style: style)
        }
    }
}
