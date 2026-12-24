import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var data: DataStore
    private let year = Calendar.current.component(.year, from: Date())

    /// 记录详情路由：点动作只查看详情，不自动开始锻炼；有氧记录查看本次数据
    private enum RecordDetail: Identifiable {
        case exercise(Exercise)
        case cardio(CardioRecord)

        var id: String {
            switch self {
            case .exercise(let ex): return "ex-\(ex.id)"
            case .cardio(let rec): return "cardio-\(rec.id.uuidString)"
            }
        }
    }

    @State private var detail: RecordDetail?

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        if !data.hasFullAccess {
                            TrialLockNotice()
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            statCard("今日热量", Formatters.kcal(Stats.kcalToday(data.sets, data.cardio)), .xdRed)
                            statCard("本周热量", Formatters.kcal(Stats.kcalWeek(data.sets, data.cardio)), .xdAmber)
                            statCard("今日距离", Formatters.km(Stats.distanceToday(data.cardio)), .xdBlue)
                            statCard("训练天数", "\(Stats.trainedDays(data.sets, data.cardio, year: year).count) 天", .xdBlueDeep)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("\(String(year)) 年训练日历").font(.title3.bold()).foregroundColor(.xdText)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 10) {
                                ForEach(1...12, id: \.self) { month in
                                    let count = trainedDays(in: month)
                                    VStack(spacing: 4) {
                                        Text("\(month)月").font(.caption2).foregroundColor(.xdSub)
                                        Text("\(count)").font(.title3.bold()).foregroundColor(count > 0 ? .xdRed : .xdSub)
                                        Text("天").font(.caption2).foregroundColor(.xdSub)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(RoundedRectangle(cornerRadius: 14).fill(count > 0 ? XDLevel.l2 : XDLevel.l1))
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline) {
                                Text("最近记录").font(.title3.bold()).foregroundColor(.xdText)
                                Spacer()
                                Text("点条目查看详情")
                                    .font(.caption2).foregroundColor(.xdSub)
                            }
                            if data.sets.isEmpty && data.cardio.isEmpty {
                                Text(data.hasFullAccess
                                     ? "还没有训练记录，回首页点「开始锻炼」先热身再开练。"
                                     : "还没有训练记录。当前为只读模式，解锁后即可开始训练并记录。")
                                    .font(.subheadline).foregroundColor(.xdSub)
                                    .padding(.vertical, 10)
                            }
                            ForEach(data.sets.suffix(8).reversed()) { set in
                                let ex = ExerciseLibrary.byID(set.exerciseID)
                                let name = ex?.name ?? set.exerciseID
                                Button {
                                    if let ex { detail = .exercise(ex) }
                                } label: {
                                    recordRow(name, "\(set.reps) 次 · \(Formatters.kcal(set.kcal))", "力量")
                                }
                                .buttonStyle(PressablePlainStyle())
                                .disabled(ex == nil)
                            }
                            ForEach(data.cardio.suffix(5).reversed()) { rec in
                                Button {
                                    detail = .cardio(rec)
                                } label: {
                                    recordRow(rec.kind, "\(Formatters.km(rec.distanceKM)) · \(Formatters.kcal(rec.kcal))", "有氧")
                                }
                                .buttonStyle(PressablePlainStyle())
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("记录")
            .sheet(item: $detail) { route in
                switch route {
                case .exercise(let ex):
                    TrainDetailView(exercise: ex)
                case .cardio(let rec):
                    CardioRecordDetailView(record: rec)
                }
            }
        }
    }

    private func statCard(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundColor(.xdSub)
            Text(value).font(.system(.title3, design: .rounded).weight(.bold)).foregroundColor(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(XDLevel.l1))
    }

    private func recordRow(_ title: String, _ detail: String, _ tag: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundColor(.xdText)
                Text(detail).font(.caption).foregroundColor(.xdSub)
            }
            Spacer()
            Text(tag).font(.caption2).foregroundColor(tag == "有氧" ? .xdBlue : .xdRed)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(XDLevel.l1))
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .foregroundColor(.xdSub)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(XDLevel.l1))
        .contentShape(Rectangle())
    }

    private func trainedDays(in month: Int) -> Int {
        let cal = Calendar.current
        return Stats.trainedDays(data.sets, data.cardio, year: year).filter { day in
            guard let date = cal.date(from: DateComponents(year: year, month: 1, day: day)) else { return false }
            return cal.component(.month, from: date) == month
        }.count
    }
}

/// 有氧记录详情：只查看当次数据，不会自动开始锻炼
struct CardioRecordDetailView: View {
    let record: CardioRecord
    @Environment(\.dismiss) private var dismiss

    private func metric(_ title: String, _ value: String, _ unit: String, _ icon: String, _ color: Color) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundColor(color)
            Text(value)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.xdText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("\(title) · \(unit)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.xdSub)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(XDLevel.l1))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(XDLevel.l3, lineWidth: 1))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle().fill(XDLevel.l2).frame(width: 76, height: 76)
                                Image(systemName: "figure.run")
                                    .font(.system(size: 30, weight: .bold))
                                    .foregroundColor(.xdBlue)
                            }
                            Text(record.kind)
                                .font(.system(size: 24, weight: .heavy, design: .rounded))
                                .foregroundColor(.xdText)
                            Text(record.date.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundColor(.xdSub)
                        }
                        .padding(.top, 8)

                        HStack(spacing: 10) {
                            metric("时长", Formatters.mmss(record.seconds), "分:秒", "clock.fill", .xdBlue)
                            metric("距离", String(format: "%.2f", record.distanceKM), "km", "location.fill", .xdBlue)
                        }
                        HStack(spacing: 10) {
                            metric("消耗", "\(Int(record.kcal.rounded()))", "kcal", "flame.fill", .xdAmber)
                            metric("平均心率", record.avgHR > 0 ? "\(record.avgHR)" : "--", "bpm", "heart.fill", .xdRed)
                        }

                        Text("这是已保存的有氧记录，查看详情不会重新开始锻炼。")
                            .font(.caption)
                            .foregroundColor(.xdSub)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                    }
                    .padding()
                }
            }
            .navigationTitle("有氧记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                        .foregroundColor(.xdRed)
                }
            }
        }
    }
}
