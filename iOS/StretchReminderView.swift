import SwiftUI

/// 训练结束后的拉伸放松提醒：训练数据已尝试写入 Apple 健康，别马上坐下或离开，花 5 分钟拉伸。
struct StretchReminderView: View {
    @EnvironmentObject var data: DataStore
    @Environment(\.dismiss) private var dismiss

    private struct Stretch: Identifiable {
        let id: String
        let part: String
        let name: String
        let duration: String
        let how: String
        let icon: String
    }

    private let stretches: [Stretch] = [
        Stretch(id: "chest", part: "胸", name: "门框 / 墙角胸肌拉伸", duration: "30 秒 / 侧",
                how: "前臂抵住门框，肘略低于肩；身体缓慢前移，胸部有拉伸感即停，不耸肩、不憋气。", icon: "figure.flexibility"),
        Stretch(id: "back", part: "背", name: "婴儿式 / 抱膝背部拉伸", duration: "30 秒",
                how: "跪姿臀部坐向脚跟，双手向前伸；或仰卧双手抱膝贴胸，缓慢呼吸放松下背。", icon: "figure.cooldown"),
        Stretch(id: "quad", part: "大腿前侧", name: "站姿抓脚股四头肌拉伸", duration: "30 秒 / 侧",
                how: "一手扶墙，另一手抓脚背拉向臀部；膝盖朝下、骨盆略后倾，不塌腰，膝盖并拢。", icon: "figure.walk"),
        Stretch(id: "ham", part: "大腿后侧", name: "坐姿体前屈腘绳肌拉伸", duration: "30 秒 / 侧",
                how: "一腿伸直、一腿屈膝，背挺直从髋部前倾；大腿后侧拉紧即停，不弓背硬压。", icon: "figure.seated.seatbelt"),
        Stretch(id: "glute", part: "臀", name: "仰卧 4 字臀部拉伸", duration: "30 秒 / 侧",
                how: "仰卧，一脚踝搭在另一侧膝上；双手抱住下侧大腿拉向胸口，臀部有拉伸感。", icon: "figure.flexibility"),
        Stretch(id: "calf", part: "小腿", name: "靠墙弓步小腿拉伸", duration: "30 秒 / 侧",
                how: "后腿伸直、脚跟踩实地面，前腿屈膝；重心前移，小腿后侧拉紧，脚尖朝前。", icon: "figure.walk"),
        Stretch(id: "shoulder", part: "肩颈", name: "斜方肌 / 肩后侧拉伸", duration: "20 秒 / 侧",
                how: "一手越过头顶轻扶对侧头部，耳朵靠向肩膀；另一手背后，自然呼吸不耸肩。", icon: "figure.mind.and.body")
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                XDTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        header
                        healthNote
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(stretches) { s in
                                stretchRow(s)
                            }
                        }
                        tipsCard
                        Button {
                            Haptics.success()
                            dismiss()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle")
                                Text("已完成拉伸放松")
                                    .font(.headline)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(JellyButtonStyle(tint: .xdGreen))
                        .padding(.top, 2)
                    }
                    .padding()
                }
            }
            .navigationTitle("拉伸放松")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }.foregroundColor(.xdSub).buttonStyle(PressablePlainStyle())
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "figure.cooldown").xdIcon(XDIcon.warmup, size: 17)
                Text("练完了，先别急着坐下")
                    .font(.title3.bold()).foregroundColor(.xdText)
            }
            Text("训练后花 5 分钟做静态拉伸（每个动作保持 20–30 秒、缓慢呼吸，有牵拉感但不痛），帮助心率回落、缓解肌肉紧绷，再补充水分和蛋白质。")
                .font(.caption).foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(XDIcon.warmup.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(XDIcon.warmup.opacity(0.28), lineWidth: 1))
    }

    private var healthNote: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "heart.text.square").xdIcon(XDIcon.heart, size: 15).padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text("训练数据已保存到 Apple 健康")
                    .font(.subheadline.weight(.heavy)).foregroundColor(.xdText)
                Text("如已授权「健康」读写，本次体能训练、消耗热量与距离（有氧）会自动出现在健康 App；未授权可到系统「健康 → 共享 → App」里开启。")
                    .font(.caption2).foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard2))
    }

    private func stretchRow(_ s: Stretch) -> some View {
        let tone = XDIcon.stretchPart(s.part)
        return HStack(alignment: .top, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tone.opacity(0.14))
                Image(systemName: s.icon).xdIcon(tone, size: 18)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(s.name).font(.subheadline.weight(.heavy)).foregroundColor(.xdText)
                    Spacer(minLength: 4)
                    Text(s.duration)
                        .font(.caption2.weight(.heavy)).foregroundColor(.xdAmber)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(Color.xdAmber.opacity(0.14)))
                        .lineLimit(1)
                }
                Text(s.part).font(.caption2.weight(.bold)).foregroundColor(.xdGreen)
                Text(s.how).font(.caption).foregroundColor(.xdSub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard))
    }

    private var tipsCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("恢复小贴士").font(.subheadline.weight(.heavy)).foregroundColor(.xdText)
            tipRow("拉伸时保持均匀呼吸，不弹震、不追求疼痛感。", icon: "wind", tone: XDIcon.warmup)
            tipRow("喝水 300–500 ml，30–60 分钟内补充蛋白质与主食。", icon: "drop", tone: XDIcon.cardio)
            tipRow("大重量训练后如关节持续疼痛或头晕，先休息并咨询医生。", icon: "cross.case", tone: XDIcon.intensity)
        }
        .font(.caption)
        .foregroundColor(.xdSub)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.xdCard2))
    }

    private func tipRow(_ text: String, icon: String, tone: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: icon).xdIcon(tone, size: 12)
            Text(text)
                .foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
