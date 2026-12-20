import SwiftUI

/// 试用到期后的全屏锁定页：App 所有功能不可用，仅保留解锁与恢复购买。
/// 解锁后原有训练记录、计划与身体资料都会保留。
struct TrialEndedView: View {
    @EnvironmentObject var data: DataStore
    @EnvironmentObject var purchase: PurchaseManager
    @State private var showPaywall = false

    private let privacyURL = URL(string: "https://xingdongpai-kit.app.workbuddy.host/privacy.html?sharecode=OJERVPGZU6")!
    private let termsURL = URL(string: "https://xingdongpai-kit.app.workbuddy.host/terms.html?sharecode=OJERVPGZU6")!

    var body: some View {
        ZStack {
            XDTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(Color.xdRed.opacity(0.14))
                            .frame(width: 104, height: 104)
                        Image(systemName: "lock.fill")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundColor(.xdRedLite)
                    }
                    .padding(.top, 56)

                    Text("\(data.trialDays) 天免费试用已结束")
                        .font(.title2.bold())
                        .foregroundColor(.xdText)

                    Text("试用期已过，App 已锁定。解锁专业版后即可继续使用，原有训练记录、每周计划与身体资料都会保留。")
                        .font(.subheadline)
                        .foregroundColor(.xdSub)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)

                    Text("不是订阅，\(purchase.product?.displayPrice ?? "¥2.00") 一次买断，永久使用。")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.xdAmber)

                    Button {
                        showPaywall = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "crown.fill")
                            Text("解锁专业版 · \(purchase.product?.displayPrice ?? "¥2.00")")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle())
                    .padding(.horizontal, 28)
                    .padding(.top, 4)

                    Button {
                        Task { await purchase.restore() }
                    } label: {
                        Text("恢复购买")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                    .padding(.horizontal, 28)

                    if !purchase.message.isEmpty {
                        Text(purchase.message)
                            .font(.caption)
                            .foregroundColor(.xdAmber)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        bullet("200 个动作库，手机与手表双端同步")
                        bullet("按最新循证文献生成的今日训练计划与建议")
                        bullet("组数、热量、年度训练日历与每周计划")
                        bullet("呼吸引导与手表吸气震动")
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
                    .padding(.horizontal, 24)
                    .padding(.top, 4)

                    HStack(spacing: 16) {
                        Link("隐私政策", destination: privacyURL)
                        Link("使用条款", destination: termsURL)
                    }
                    .font(.caption)
                    .foregroundColor(.xdSub)
                    .padding(.vertical, 12)
                }
            }
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .onChange(of: purchase.isPro) { _, newValue in
            if newValue { data.setPro(true) }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundColor(.xdRed)
            Text(text).font(.subheadline).foregroundColor(.xdText)
            Spacer(minLength: 0)
        }
    }
}
