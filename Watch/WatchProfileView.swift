import SwiftUI

struct WatchProfileView: View {
    @EnvironmentObject var data: DataStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    Text(data.isPro ? "专业版" : (data.trialActive ? "专业版试用" : "只读模式"))
                        .font(.headline)
                        .foregroundColor(data.isPro ? .xdAmber : (data.trialActive ? .xdBlueHi : .xdSub))

                    if !data.isPro {
                        Text(data.trialActive ? "试用还剩 \(data.trialLeftText)" : "试用已结束 · 可查看记录 · 请在 iPhone 解锁")
                            .font(.caption2)
                            .foregroundColor(data.trialActive ? .xdAmber : .xdSub)
                            .multilineTextAlignment(.center)
                    }

                    infoRow("目标", data.profile.goal)
                    infoRow("体重", String(format: "%.0f kg", data.profile.weight))
                    infoRow("BMI", String(format: "%.1f", data.profile.bmi))
                    infoRow("今日热量", Formatters.kcal(Stats.kcalToday(data.sets, data.cardio)))

                    Text("详细资料请在 iPhone 上编辑")
                        .font(.caption2).foregroundColor(.xdSub)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
                .padding(.vertical, 4)
            }
            .navigationTitle("我的")
        }
    }

    private func infoRow(_ key: String, _ value: String) -> some View {
        HStack {
            Text(key).foregroundColor(.xdSub)
            Spacer()
            Text(value).foregroundColor(.xdText).fontWeight(.semibold)
        }
        .font(.caption)
        .padding(.vertical, 4)
    }
}
