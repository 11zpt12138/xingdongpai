import ActivityKit
import SwiftUI
import WidgetKit

@main
struct XingDongPaiLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        WorkoutLiveActivityWidget()
    }
}

struct WorkoutLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            WorkoutLockScreenView(state: context.state)
                .activityBackgroundTint(Color(red: 0.10, green: 0.05, blue: 0.06))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            let island = DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(Color(red: 0.95, green: 0.25, blue: 0.22))
                                .frame(width: 32, height: 32)
                            Image(systemName: activityIcon(kind: state.kind, mode: state.mode))
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(state.mode == "cardio" ? "有氧进行中" : "力量训练中")
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                            Text(state.kind)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.white.opacity(0.65))
                        }
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.startedAt, style: .timer)
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(Color(red: 1.0, green: 0.46, blue: 0.42))
                        .multilineTextAlignment(.trailing)
                        .frame(minWidth: 70, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 8) {
                        metric("flame.fill", "\(Int(state.kcal.rounded())) 千卡", Color.orange)
                        if state.mode == "cardio" {
                            metric("location.fill", String(format: "%.2f 公里", state.distanceKM), Color(red: 0.50, green: 0.75, blue: 1.0))
                        } else {
                            metric("checkmark.circle.fill", "\(state.setsDone) 组", Color(red: 0.45, green: 0.85, blue: 0.60))
                        }
                        metric("heart.fill", state.heartRate > 0 ? "\(state.heartRate)" : "--", Color(red: 1.0, green: 0.35, blue: 0.32))
                    }
                }
            } compactLeading: {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.95, green: 0.25, blue: 0.22))
                        .frame(width: 24, height: 24)
                    Image(systemName: activityIcon(kind: state.kind, mode: state.mode))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                }
            } compactTrailing: {
                Text(state.startedAt, style: .timer)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(Color(red: 1.0, green: 0.46, blue: 0.42))
                    .frame(maxWidth: 46, alignment: .trailing)
            } minimal: {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.95, green: 0.25, blue: 0.22))
                        .frame(width: 22, height: 22)
                    Image(systemName: activityIcon(kind: state.kind, mode: state.mode))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            return island.keylineTint(Color(red: 0.95, green: 0.25, blue: 0.22))
        }
    }

    private func metric(_ icon: String, _ text: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(color)
            Text(text)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(Capsule().fill(Color.white.opacity(0.08)))
    }
}

private struct WorkoutLockScreenView: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color(red: 0.95, green: 0.25, blue: 0.22))
                    .frame(width: 44, height: 44)
                Image(systemName: activityIcon(kind: state.kind, mode: state.mode))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(state.mode == "cardio" ? "有氧进行中 · \(state.kind)" : "力量训练 · \(state.kind)")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("健身记录")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.6))
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 3) {
                Text(state.startedAt, style: .timer)
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(Color(red: 1.0, green: 0.46, blue: 0.42))
                    .multilineTextAlignment(.trailing)
                Text(state.mode == "cardio"
                     ? String(format: "%.2f km · %d kcal", state.distanceKM, Int(state.kcal.rounded()))
                     : "\(state.setsDone) 组 · \(Int(state.kcal.rounded())) kcal")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.72))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .padding(14)
    }
}

private func activityIcon(kind: String, mode: String) -> String {
    guard mode == "cardio" else { return "dumbbell.fill" }
    switch kind {
    case "跑步": return "figure.run"
    case "爬坡走": return "figure.hiking"
    case "单车": return "figure.outdoor.cycle"
    case "划船机": return "figure.rower"
    default: return "figure.mixed.cardio"
    }
}
