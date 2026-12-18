import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var data: DataStore
    @EnvironmentObject var purchase: PurchaseManager
    @EnvironmentObject var health: HealthKitManager

    @State private var draft = UserProfile()
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        VStack(spacing: 6) {
                            Circle().fill(LinearGradient(colors: [.xdRed, .xdAmber], startPoint: .top, endPoint: .bottom))
                                .frame(width: 68, height: 68)
                                .overlay(Image(systemName: "person.fill").font(.title).foregroundColor(.xdText))
                            Text(data.isPro ? "型动派 · 专业版" : "型动派 · 免费版")
                                .font(.headline).foregroundColor(.xdText)
                            Text(data.isPro ? "已永久解锁" : "¥2 买断永久使用")
                                .font(.caption).foregroundColor(.xdAmber)
                        }
                        .padding(.top, 8)

                        Group {
                            Picker("性别", selection: $draft.gender) {
                                Text("男").tag("男"); Text("女").tag("女")
                            }
                            .pickerStyle(.segmented)

                            Stepper("年龄  \(draft.age) 岁", value: $draft.age, in: 10...90)
                            Stepper("身高  \(Int(draft.height)) cm", value: $draft.height, in: 120...220, step: 1)
                            Stepper("体重  \(Int(draft.weight)) kg", value: $draft.weight, in: 30...200, step: 1)

                            Picker("目标", selection: $draft.goal) {
                                Text("减脂").tag("减脂")
                                Text("增肌").tag("增肌")
                                Text("塑形").tag("塑形")
                                Text("健康").tag("健康")
                            }
                            .pickerStyle(.segmented)
                        }
                        .foregroundColor(.xdText)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("科学身体数据").font(.headline).foregroundColor(.xdText)
                            HStack { Text("BMI"); Spacer(); Text(String(format: "%.1f", draft.bmi)).foregroundColor(bmiColor) }
                            HStack {
                                Text("建议体脂率")
                                Spacer()
                                Text(String(format: "%.0f–%.0f%%", draft.healthyBodyFatRange.lowerBound, draft.healthyBodyFatRange.upperBound))
                                    .foregroundColor(.xdAmber)
                            }
                            HStack { Text("参考目标体脂"); Spacer(); Text(String(format: "%.0f%%", draft.suggestedBodyFat)).foregroundColor(.xdRed) }
                            Text("参考：男性必需体脂 3–5%、健康 10–20%；女性必需 10–13%、健康 18–28%。BMI 仅作粗略筛查，不替代医学检查。")
                                .font(.caption2).foregroundColor(.xdSub)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard2))

                        Button { save() } label: {
                            Text("保存资料").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(JellyButtonStyle())

                        if !data.isPro {
                            Button { showPaywall = true } label: {
                                HStack {
                                    Image(systemName: "crown.fill")
                                    VStack(alignment: .leading) {
                                        Text("解锁专业版").font(.headline)
                                        Text(purchase.product?.displayPrice ?? "¥2.00").font(.caption)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                }
                                .padding(.horizontal, 16)
                            }
                            .buttonStyle(JellyButtonStyle(tint: .xdIndigo))
                        }

                        if data.isPro {
                            Button { Task { await purchase.restore() } } label: {
                                Text("恢复购买").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(JellyButtonStyle(tint: .xdCard2))
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("我的")
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .onAppear { draft = data.profile }
        }
    }

    private var bmiColor: Color {
        switch draft.bmi {
        case ..<18.5: return .xdIndigo
        case ..<24: return .green
        case ..<28: return .xdAmber
        default: return .xdRed
        }
    }

    private func save() {
        data.updateProfile(draft)
        health.configure(age: draft.age)
        Haptics.success()
    }
}
