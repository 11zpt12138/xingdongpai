import SwiftUI

/// 心率异常弹窗：与 HealthKitManager 的连续震动配合。
struct HeartRateAlertModifier: ViewModifier {
    @EnvironmentObject var health: HealthKitManager

    func body(content: Content) -> some View {
        content.alert(health.hrAlert?.title ?? "心率提醒",
                      isPresented: Binding(
                        get: { health.hrAlert != nil },
                        set: { if !$0 { health.acknowledgeHRAlert() } }
                      )) {
            Button("我知道了", role: .cancel) {
                health.acknowledgeHRAlert()
            }
        } message: {
            Text(health.hrAlert?.message ?? "")
        }
    }
}

extension View {
    /// 心率超过安全上限：弹窗提醒（震动由 HealthKitManager 的脉冲定时器持续触发）
    func heartRateAlert() -> some View {
        modifier(HeartRateAlertModifier())
    }
}

/// 重量超过平均水平时的夸奖 + 安全提醒卡片（手机 / 手表共用）
struct PraiseBanner: View {
    let praise: LiftPraise
    var compact: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 2 : 5) {
            HStack(alignment: .top, spacing: 5) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: compact ? 9 : 13, weight: .bold))
                    .foregroundColor(.xdAmber)
                Text(praise.title)
                    .font(.system(size: compact ? 10 : 14, weight: .heavy, design: .rounded))
                    .foregroundColor(.xdText)
                    .lineLimit(compact ? 2 : nil)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !compact {
                Text(praise.detail)
                    .font(.caption2)
                    .foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(praise.safety)
                .font(.system(size: compact ? 8.5 : 11, weight: .semibold))
                .foregroundColor(.xdAmber)
                .lineLimit(compact ? 2 : nil)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(compact ? 6 : 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: compact ? 12 : 16, style: .continuous).fill(Color.xdCard2))
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 12 : 16, style: .continuous)
                .stroke(Color.xdAmber.opacity(0.55), lineWidth: 1)
        )
    }
}
