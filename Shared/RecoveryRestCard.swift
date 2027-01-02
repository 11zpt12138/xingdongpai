import SwiftUI

/// 组间休息卡片：倒计时 + 实时心率回落 + 「恢复够了会自动加一组」的状态提示
struct RecoveryRestCard: View {
    let bpm: Int
    let maxHR: Int
    let restLeft: Int
    let restTotal: Int
    let phase: RecoveryAutoSetEngine.Phase
    let hint: String
    let autoAdded: Int
    let autoAddOn: Bool
    let onSkip: () -> Void
    let onToggleAutoAdd: () -> Void

    private var progress: Double {
        guard restTotal > 0 else { return 0 }
        return min(1, max(0, 1 - Double(restLeft) / Double(restTotal)))
    }

    private var tone: Color {
        switch phase {
        case .qualified: return .xdGreen
        case .resting: return .xdBlue
        case .idle: return .xdSub
        }
    }

    private var hrPercentText: String {
        guard maxHR > 0, bpm > 0 else { return "—" }
        return "\(Int((Double(bpm) / Double(maxHR) * 100).rounded()))% HRmax"
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.10), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(tone, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 1) {
                        Text(Formatters.mmss(max(0, restLeft)))
                            .font(.system(size: 22, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.xdText)
                            .contentTransition(.numericText(value: Double(max(0, restLeft))))
                            .animation(.snappy(duration: 0.25), value: restLeft)
                        Text("休息")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundColor(.xdSub)
                    }
                }
                .frame(width: 88, height: 88)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(bpm > 0 ? .xdRed : .xdSub)
                        Text(bpm > 0 ? "\(bpm)" : "—")
                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.xdText)
                            .contentTransition(.numericText(value: Double(bpm)))
                            .animation(.snappy(duration: 0.25), value: bpm)
                        Text("bpm")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(.xdSub)
                        Text(hrPercentText)
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.xdSub)
                    }
                    Text(hint)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(tone)
                        .fixedSize(horizontal: false, vertical: true)
                    if autoAdded > 0 {
                        Text("本动作已自动加 \(autoAdded) 组")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundColor(.xdAmber)
                            .contentTransition(.numericText(value: Double(autoAdded)))
                            .animation(.snappy(duration: 0.25), value: autoAdded)
                    }
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                Button {
                    onToggleAutoAdd()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: autoAddOn ? "bolt.heart.fill" : "bolt.heart")
                            .font(.system(size: 12, weight: .bold))
                        Text(autoAddOn ? "自动加组 开" : "自动加组 关")
                            .font(.caption.weight(.heavy))
                    }
                    .foregroundColor(autoAddOn ? .xdGreen : .xdSub)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.xdCard2))
                }
                .buttonStyle(PressablePlainStyle())
                .accessibilityLabel(autoAddOn ? "关闭恢复良好自动加组" : "开启恢复良好自动加组")

                Button {
                    onSkip()
                } label: {
                    Text("跳过休息 · 下一组")
                        .font(.subheadline.weight(.heavy))
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                }
                .buttonStyle(JellyButtonStyle(tint: Color.xdCard2))
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.xdCard))
    }
}

/// 自动加组横幅：「恢复得比计划快 · 已自动加 1 组」+ 撤销
struct AutoSetBannerView: View {
    let event: AutoSetEvent
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.xdGreen)
                Text(event.headline)
                    .font(.subheadline.weight(.heavy))
                    .foregroundColor(.xdText)
                Spacer(minLength: 4)
                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.xdSub)
                }
                .buttonStyle(PressablePlainStyle())
                .accessibilityLabel("关闭提示")
            }
            Text(event.detail)
                .font(.caption)
                .foregroundColor(.xdSub)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button {
                    onUndo()
                } label: {
                    Text("撤销这一组")
                        .font(.caption.weight(.heavy))
                        .foregroundColor(.xdText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.xdCard2))
                }
                .buttonStyle(PressablePlainStyle())
                Button {
                    onDismiss()
                } label: {
                    Text("保留 · 继续练")
                        .font(.caption.weight(.heavy))
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                }
                .buttonStyle(JellyButtonStyle(tint: .xdGreen))
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.xdCard))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(Color.xdGreen.opacity(0.55), lineWidth: 1))
        // ⑥ 自动加组生效：缓慢旋转绿渐变描边 + 呼吸光晕
        .auraGlowBorder(isActive: true, cornerRadius: 16)
    }
}
