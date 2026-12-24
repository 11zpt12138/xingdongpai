import SwiftUI

struct PaywallView: View {
    @EnvironmentObject var purchase: PurchaseManager
    @EnvironmentObject var data: DataStore
    @Environment(\.dismiss) private var dismiss

    private let privacyURL = URL(string: "https://xingdongpai-kit.app.workbuddy.host/privacy.html?sharecode=OJERVPGZU6")!
    private let termsURL = URL(string: "https://xingdongpai-kit.app.workbuddy.host/terms.html?sharecode=OJERVPGZU6")!

    var body: some View {
        ZStack {
            XDTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 54))
                        .foregroundStyle(LinearGradient(colors: [.xdAmber, .xdRed], startPoint: .top, endPoint: .bottom))
                        .padding(.top, 20)

                    Text("健身记录 · 专业版").font(.largeTitle.bold()).foregroundColor(.xdText)

                    if data.trialActive {
                        Text("免费试用中 · 还剩 \(data.trialLeftText)\n一次购买，永久使用。不是订阅，不会自动续费。")
                            .font(.subheadline).foregroundColor(.xdSub)
                            .multilineTextAlignment(.center)
                    } else {
                        Text("\(data.trialDays) 天免费试用已结束\n一次购买，永久使用。不是订阅，不会自动续费。")
                            .font(.subheadline).foregroundColor(.xdSub)
                            .multilineTextAlignment(.center)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        feature("全年训练日历与统计")
                        feature("基于目标的训练推荐")
                        feature("自定义每周训练计划")
                        feature("呼吸引导与手表震动")
                        feature("双端实时同步")
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18).fill(XDLevel.l1))

                    Button {
                        Task { await purchase.purchase() }
                    } label: {
                        HStack {
                            if purchase.busy { ProgressView().tint(.xdText) }
                            Text("购买专业版 · \(purchase.displayPriceText)")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle())
                    .disabled(purchase.busy)

                    Button { Task { await purchase.restore() } } label: {
                        Text("恢复购买").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                    .disabled(purchase.busy)

                    if purchase.product == nil {
                        Text("商品信息加载中；若一直未加载，点上方购买按钮会重新获取。")
                            .font(.caption2).foregroundColor(.xdSub)
                            .multilineTextAlignment(.center)
                    }

                    if !purchase.message.isEmpty {
                        Text(purchase.message).font(.caption).foregroundColor(.xdAmber)
                            .multilineTextAlignment(.center)
                    }
                    Text("新用户首次打开自动享 \(data.trialDays) 天专业版免费试用，训练、记录、建议、每周计划、呼吸引导与手表震动均可完整体验。试用到期后进入只读模式：仍可查看历史训练记录、动作库、往期统计与年度日历，但不能开始新训练或新增记录；¥2 一次买断解锁后即可继续训练，原有记录都会保留。")
                        .font(.caption2)
                        .foregroundColor(.xdSub)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)

                    HStack(spacing: 16) {
                        Link("隐私政策", destination: privacyURL)
                        Link("使用条款", destination: termsURL)
                    }
                    .font(.caption).foregroundColor(.xdSub)
                }
                .padding()
            }
        }
        .onChange(of: purchase.isPro) { newValue in
            if newValue { data.setPro(true); dismiss() }
        }
    }

    private func feature(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundColor(.xdRed)
            Text(text).foregroundColor(.xdText)
            Spacer()
        }
        .font(.subheadline)
    }
}
