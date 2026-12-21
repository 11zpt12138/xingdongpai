import Foundation

/// 个性化心率安全区间：由性别、年龄、体重（BMI）、训练阶段与运动类型共同决定。
///
/// 依据：
/// - 男性最大心率 208 − 0.7 × 年龄（Tanaka 2001，PMID 11153730）
/// - 女性最大心率 206 − 0.88 × 年龄（Gulati 2010，PMID 20585008）
/// - ACSM 强度分级：中等 ≈ 64–76% HRmax，较剧烈 ≈ 77–95% HRmax
/// - 超重 / 肥胖者强度上限更保守（Pinet 2008，PMID 18483474）
struct HeartRateSafety: Equatable {
    let age: Int
    let gender: String
    let weight: Double
    let bmi: Double
    let level: TrainingLevel

    init(profile: UserProfile) {
        let a = min(max(profile.age, 14), 85)
        age = a
        gender = profile.gender
        weight = profile.weight
        bmi = profile.bmi
        level = profile.level
    }

    /// 预测最大心率（bpm）
    var maxHR: Int {
        let raw = gender == "女"
            ? (206.0 - 0.88 * Double(age))
            : (208.0 - 0.7 * Double(age))
        return max(100, Int(raw.rounded()))
    }

    /// 展示用的公式说明
    var formulaText: String {
        gender == "女"
            ? "女性：206 − 0.88 × \(age) = \(maxHR) bpm（Gulati 2010）"
            : "男性：208 − 0.7 × \(age) = \(maxHR) bpm（Tanaka 2001）"
    }

    /// 某次运动的安全心率范围
    struct SafeRange: Equatable {
        let targetLow: Int
        let targetHigh: Int
        /// 安全上限：超过即提醒
        let warningHigh: Int
        /// 危险线：超过升级为紧急提醒
        let criticalHigh: Int
        let exerciseText: String
        let adjustmentNote: String

        var rangeText: String { "\(targetLow)–\(targetHigh) bpm" }
    }

    /// 按运动类型（力量 / 有氧）给出区间；力量与有氧的强度上限不同
    func range(for mode: String, cardioKind: String? = nil) -> SafeRange {
        let isCardio = mode == "cardio"
        // 基础强度：力量 55–85% HRmax，有氧 60–88% HRmax（落在 ACSM 较剧烈 77–95% 内并留安全余量）
        let lowPct = isCardio ? 0.60 : 0.55
        let highPct = isCardio ? 0.88 : 0.85
        var upper = Int((Double(maxHR) * highPct).rounded())
        let low = Int((Double(maxHR) * lowPct).rounded())

        var notes: [String] = []
        // BMI 校正：超重 −3 bpm、肥胖 −5 bpm（Pinet 2008：肥胖者同 %HRmax 相对负荷更高）
        if bmi >= 28 {
            upper -= 5
            notes.append("BMI ≥28 上限 −5")
        } else if bmi >= 24 {
            upper -= 3
            notes.append("BMI 24–27.9 上限 −3")
        }
        // 阶段校正：新手再保守 3 bpm
        if level == .beginner {
            upper -= 3
            notes.append("新手 −3")
        }
        // 最低不低于 70% HRmax，避免校正过度
        upper = max(upper, Int(Double(maxHR) * 0.70))
        let critical = min(maxHR, upper + 8)
        let kind = isCardio ? "有氧（\(cardioKind ?? "有氧")）" : "力量"
        return SafeRange(
            targetLow: low,
            targetHigh: upper,
            warningHigh: upper,
            criticalHigh: critical,
            exerciseText: kind,
            adjustmentNote: notes.isEmpty ? "按年龄 / 性别 / 阶段基础值" : notes.joined(separator: "，")
        )
    }

    func bounds(for active: ActiveSession) -> SafeRange {
        range(for: active.mode, cardioKind: active.cardioKind)
    }

    /// 用于「训练建议」页展示的完整说明
    var explanation: String {
        let femaleText = gender == "女"
            ? "女性最大心率按 206 − 0.88 × 年龄（Gulati 2010）"
            : "男性最大心率按 208 − 0.7 × 年龄（Tanaka 2001）"
        return "\(femaleText)，你的预测最大心率为 \(maxHR) bpm。力量训练安全区间为 55–85% HRmax，有氧为 60–88% HRmax；BMI ≥24 上限再减 3 bpm、≥28 减 5 bpm，新手再减 3 bpm。超过上限会连续震动并弹窗提醒。"
    }
}

/// 一次心率异常事件（用于弹窗与连续震动）
struct HRAlert: Identifiable, Equatable {
    let id = UUID()
    let bpm: Int
    let range: HeartRateSafety.SafeRange
    let exercise: String
    let date: Date

    var isCritical: Bool { bpm >= range.criticalHigh }

    var title: String {
        isCritical ? "心率过高 · 请立即降低强度" : "心率超过安全上限"
    }

    var message: String {
        "当前 \(bpm) bpm，已超过「\(exercise)」安全上限 \(range.warningHigh) bpm（建议 \(range.rangeText)）。请放慢节奏、深呼吸、别憋气；如伴胸闷、胸痛、头晕或心悸，请立即停止并就医。"
    }
}
