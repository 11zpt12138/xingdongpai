import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var data: DataStore
    private let year = Calendar.current.component(.year, from: Date())

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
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
                                    .background(RoundedRectangle(cornerRadius: 14).fill(count > 0 ? Color.xdRed.opacity(0.14) : Color.xdCard))
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("最近记录").font(.title3.bold()).foregroundColor(.xdText)
                            ForEach(data.sets.suffix(8).reversed()) { set in
                                let name = ExerciseLibrary.byID(set.exerciseID)?.name ?? set.exerciseID
                                recordRow(name, "\(set.reps) 次 · \(Formatters.kcal(set.kcal))", "力量")
                            }
                            ForEach(data.cardio.suffix(5).reversed()) { rec in
                                recordRow(rec.kind, "\(Formatters.km(rec.distanceKM)) · \(Formatters.kcal(rec.kcal))", "有氧")
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("记录")
        }
    }

    private func statCard(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundColor(.xdSub)
            Text(value).font(.system(.title3, design: .rounded).weight(.bold)).foregroundColor(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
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
                .background(Capsule().fill(Color.xdCard2))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard))
    }

    private func trainedDays(in month: Int) -> Int {
        let cal = Calendar.current
        return Stats.trainedDays(data.sets, data.cardio, year: year).filter { day in
            guard let date = cal.date(from: DateComponents(year: year, month: 1, day: day)) else { return false }
            return cal.component(.month, from: date) == month
        }.count
    }
}
