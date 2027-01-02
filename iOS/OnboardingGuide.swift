import SwiftUI

/// 使用引导（教程）：首次进入 / 从「我的」里手动打开都会看到。
/// 底部有一个「下次自动关闭」开关，勾上之后启动时不再自动弹出（可以在「我的 → 使用引导」随时再看）。
struct OnboardingGuideView: View {
    /// 教程里勾了「下次自动关闭」后，启动不再自动弹
    @AppStorage("xd.guide.autoClose") private var autoClose = false
    @AppStorage("xd.guide.seen") private var seen = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0

    private struct Step: Identifiable {
        let id: Int
        let icon: String
        let title: String
        let detail: String
    }

    private let steps: [Step] = [
        Step(id: 0, icon: "figure.strengthtraining.traditional",
             title: "今天练什么，第一屏就告诉你",
             detail: "3D 动作演示 + 一句今日目标。点红色胶囊「开始训练」直接进训练，往下滑还能看到计划、动作库和有氧。"),
        Step(id: 1, icon: "arrow.up.and.down",
             title: "往下拖一下 = 退出这一页",
             detail: "任何详情页、训练面板、购买页，从屏幕上方往下一拖就关掉，不用去找返回键。拖到一半松手会回弹，不会误退。"),
        Step(id: 2, icon: "hand.tap.fill",
             title: "动作点开就能看细节",
             detail: "计划、动作库里任意一条点一下，要领、组数、注意点都在里面；训练中还能随时切到下一个动作。"),
        Step(id: 3, icon: "person.text.rectangle.fill",
             title: "资料在我的里改",
             detail: "年龄、身高、体重整行都能点，点哪都进编辑，直接改数字；编辑时点空白处键盘自动收起，点「保存资料」生效。"),
        Step(id: 4, icon: "applewatch",
             title: "手表跟手机同一套配色",
             detail: "开始训练后手表只显示当前动作、第几组和心率，组间会震一下提醒你；手机端记录会自动同步。")
    ]

    var body: some View {
        ZStack {
            XDTheme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                pager
                dots
                footer
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 18)
        }
        .swipeDownToDismiss()
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("使用引导")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(.xdText)
                Text("\(page + 1) / \(steps.count) · 一分钟看完")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.xdSub)
            }
            Spacer()
            Button {
                finish(force: true)
            } label: {
                Text("跳过")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.xdSub)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(PressablePlainStyle())
        }
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private var pager: some View {
        TabView(selection: $page) {
            ForEach(steps) { step in
                stepCard(step)
                    .tag(step.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(maxHeight: .infinity)
    }

    private func stepCard(_ step: Step) -> some View {
        VStack {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Text(String(format: "%02d", step.id + 1))
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundColor(.xdAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.xdAccent.opacity(0.15)))
                    Spacer(minLength: 0)
                    Image(systemName: step.icon)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundColor(.xdAccent)
                }

                Text(step.title)
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundColor(.xdText)
                    .fixedSize(horizontal: false, vertical: true)

                Text(step.detail)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.xdSub)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.white.opacity(0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }

    private var dots: some View {
        HStack(spacing: 7) {
            ForEach(steps) { step in
                Capsule()
                    .fill(page == step.id ? Color.xdAccent : Color.white.opacity(0.18))
                    .frame(width: page == step.id ? 22 : 7, height: 7)
                    .animation(XDMotion.spring(reduceMotion, response: 0.3, damping: 0.8), value: page)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
    }

    private var footer: some View {
        VStack(spacing: 12) {
            Button {
                if page < steps.count - 1 {
                    withAnimation(XDMotion.spring(reduceMotion, response: 0.32, damping: 0.86)) { page += 1 }
                } else {
                    finish()
                }
            } label: {
                Text(page < steps.count - 1 ? "下一步" : "开始使用")
                    .font(.system(size: 16, weight: .bold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(JellyButtonStyle(tint: .xdAccent))

            // 「下次自动关闭」：勾上之后启动不再自动出现引导
            Button {
                autoClose.toggle()
                Haptics.tap()
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: autoClose ? "checkmark.square.fill" : "square")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(autoClose ? .xdAccent : .xdSub)
                    Text("下次自动关闭，不再显示引导")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(autoClose ? .xdText : .xdSub)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard2))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(autoClose ? Color.xdAccent.opacity(0.45) : Color.white.opacity(0.08), lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(PressablePlainStyle())
        }
    }

    private func finish(force: Bool = false) {
        seen = true
        // 「跳过」= 以后别再自动弹；正常看完则完全听底部那个开关的
        if force { autoClose = true }
        Haptics.success()
        dismiss()
    }
}

extension OnboardingGuideView {
    /// 启动时是否需要自动弹出引导
    static var shouldAutoPresent: Bool {
        !UserDefaults.standard.bool(forKey: "xd.guide.autoClose")
    }
}
