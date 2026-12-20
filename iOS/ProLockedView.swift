import SwiftUI

/// 试用到期后，专业版功能的锁定页（记录 / 建议等）。
/// 试用期内不会看到这里；购买 ¥2 后永久解锁。
struct ProLockedView: View {
    let feature: String
    let icon: String

    @EnvironmentObject var data: DataStore
    @EnvironmentObject var purchase: PurchaseManager
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                VStack(spacing: 16) {
                    Spacer()
                    ZStack {
                        Circle()
                            .fill(Color.xdRed.opacity(0.14))
                            .frame(width: 92, height: 92)
                        Image(systemName: "lock.fill")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundColor(.xdRedLite)
                    }
                    Text("\(feature) · 专业版功能")
                        .font(.title3.bold())
                        .foregroundColor(.xdText)
                    Text("\(data.trialDays) 天免费试用已结束。解锁专业版后即可继续使用训练记录、每周计划、呼吸引导与手表震动。")
                        .font(.subheadline)
                        .foregroundColor(.xdSub)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    Text("不是订阅，¥2 一次买断，永久使用。")
                        .font(.caption)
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
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.xdSub)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PressablePlainStyle())
                    .padding(.horizontal, 28)

                    if !purchase.message.isEmpty {
                        Text(purchase.message)
                            .font(.caption)
                            .foregroundColor(.xdAmber)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    Spacer()
                }
            }
            .navigationTitle(feature)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .onChange(of: purchase.isPro) { _, newValue in
                if newValue { data.setPro(true) }
            }
        }
    }
}
