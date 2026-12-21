import Foundation

/// 重量超过平均水平时的夸奖 + 安全提醒
struct LiftPraise: Equatable {
    let title: String
    let detail: String
    let safety: String
}

/// 平均重量参考（Strength Level 公开数据集 / Strength Standards 的 Intermediate 档，约强于 50% 记录者）。
/// 用 Epley 公式把「重量 × 次数」换算成估算 1RM，再与同性别、同体重的平均 1RM 比较。
enum StrengthStandards {
    /// 夸奖语（运动社群常用表达整理）
    static let praiseLines: [String] = [
        "超过同性别、同体重训练者的平均水平了，厉害！",
        "这个重量已经在平均线之上，力量涨得很扎实，牛！",
        "真猛！你的重量超过了大多数训练者，继续保持。",
        "相当能打！已经超过平均水平，这份坚持看得见。",
        "超过平均线了，真不错！稳扎稳打就是你的节奏。"
    ]

    /// 安全提醒（每次夸奖都附带）
    static let safetyLine = "安全第一：动作不变形才加重量；大重量请同伴保护或用安全架；发力呼气不憋气；如有关节疼痛、头晕、胸闷立即降重或停止。"

    /// 动作平衡参考：平均 1RM / 体重（Intermediate 档，按性别）
    private static func baselineRatio(for ex: Exercise, female: Bool) -> Double? {
        let name = ex.name
        var base: Double
        if name.contains("卧推") {
            base = female ? 0.75 : 1.25
        } else if name.contains("深蹲") {
            base = female ? 1.25 : 1.75
        } else if name.contains("硬拉") {
            if name.contains("罗马尼亚") || name.contains("直腿") {
                base = female ? 1.20 : 1.60
            } else {
                base = female ? 1.50 : 2.00
            }
        } else if name.contains("推举") || name.contains("推肩") || name.contains("肩推") {
            base = female ? 0.50 : 0.80
        } else if name.contains("划船") {
            base = female ? 0.75 : 1.00
        } else if name.contains("臀推") {
            base = female ? 1.10 : 1.50
        } else if name.contains("腿举") || name.contains("腿屈伸") || name.contains("哈克") {
            base = female ? 1.00 : 1.50
        } else if name.contains("弯举") && !name.contains("腿弯举") {
            base = female ? 0.20 : 0.35
        } else if name.contains("侧平举") || name.contains("飞鸟") {
            base = female ? 0.10 : 0.16
        } else {
            // 其余动作按器械给出保守参考
            switch ex.equipment {
            case "杠铃": base = female ? 0.50 : 0.75
            case "哑铃": base = female ? 0.22 : 0.32
            case "器械": base = female ? 0.45 : 0.65
            case "绳索": base = female ? 0.22 : 0.32
            case "负重": base = female ? 0.15 : 0.22
            default: return nil // 自重 / 弹力带 不按重量夸奖
            }
            return base
        }
        // 非杠铃器械相对杠铃打折：器械 0.9、哑铃按单只 0.55、绳索 0.5、负重 0.45
        switch ex.equipment {
        case "杠铃": return base
        case "器械": return base * 0.90
        case "哑铃": return base * 0.55
        case "绳索": return base * 0.50
        case "负重": return base * 0.45
        default: return base
        }
    }

    /// Epley 估算 1RM
    static func estimated1RM(weight: Double, reps: Int) -> Double {
        guard weight > 0, reps > 0 else { return 0 }
        let r = Double(min(reps, 15))
        return weight * (1 + r / 30)
    }

    /// 该动作在平均水平的参考工作重量（与用户当前次数对应）
    static func averageWorkingWeight(for ex: Exercise, profile: UserProfile, reps: Int) -> Double? {
        guard let ratio = baselineRatio(for: ex, female: profile.gender == "女"),
              profile.weight > 0 else { return nil }
        let avg1RM = profile.weight * ratio
        let factor = 1 + Double(min(max(reps, 1), 15)) / 30
        return avg1RM / factor
    }

    /// 重量超过平均水平时返回夸奖 + 安全提醒；未超过或自重动作返回 nil
    static func praise(for ex: Exercise, weight: Double, reps: Int, profile: UserProfile) -> LiftPraise? {
        guard weight > 0, reps > 0,
              let avg = averageWorkingWeight(for: ex, profile: profile, reps: reps) else { return nil }
        guard weight > avg else { return nil }
        let line = praiseLines.randomElement() ?? praiseLines[0]
        let rm = estimated1RM(weight: weight, reps: reps)
        return LiftPraise(
            title: line,
            detail: "\(ex.name) \(fmt(weight)) kg × \(reps) 次，估算 1RM \(fmt(rm)) kg，高于同性别、同体重的平均参考（约 \(fmt(avg)) kg × \(reps) 次，Strength Level Intermediate 档）。",
            safety: safetyLine
        )
    }

    private static func fmt(_ v: Double) -> String {
        v == v.rounded() ? String(format: "%.0f", v) : String(format: "%.1f", v)
    }
}
