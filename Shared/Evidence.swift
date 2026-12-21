import Foundation

// MARK: - 循证文献

/// 一条可核验的论文 / 指南依据。建议页完整展示引用、结论与适用边界。
struct EvidenceReference: Identifiable, Hashable {
    let id: String
    /// 短标签，例如「ACSM 2026」
    let tag: String
    /// 来源类型，例如「立场声明」「伞状综述」
    let source: String
    /// 研究设计、样本量与核心结论
    let finding: String
    /// 如何落到本 App 的建议与计划里
    let application: String
    /// 完整引用（作者、期刊、年卷期页）
    let citation: String
    /// DOI 或 PubMed 链接
    let link: String
    let pmid: String?
}

enum EvidenceBase {
    /// 2026 年 ACSM 立场声明：现行抗阻训练处方的最新上位综述（137 篇系统综述、>30,000 名健康成人）。
    static let acsm2026 = EvidenceReference(
        id: "acsm2026",
        tag: "ACSM 2026",
        source: "立场声明 · 伞状综述",
        finding: "力量提升：≥80% 1RM、全幅度、2–3 组、复合动作放训练前段、每肌群每周 ≥2 次；肌肥大：每肌群每周 ≥10 组、离心超负荷。训练至力竭、器械类型、动作复杂度、节奏与周期化没有稳定的额外获益。",
        application: "计划把深蹲、卧推、划船等复合动作放前面；新手 2 组起步、进阶 10–16 组/周、高级 14–20 组/周；动作做全幅度，不要求每组力竭。",
        citation: "Currier BS, D'Souza AC, Singh MAF, et al. American College of Sports Medicine Position Stand: Resistance Training Prescription for Muscle Function, Hypertrophy, and Physical Performance in Healthy Adults: An Overview of Reviews. Med Sci Sports Exerc. 2026;58(4):851–872.",
        link: "https://doi.org/10.1249/MSS.0000000000003897",
        pmid: nil
    )

    /// 2026 年剂量反应元回归：周组数与频率的最新定量证据。
    static let pelland2026 = EvidenceReference(
        id: "pelland2026",
        tag: "Pelland 2026",
        source: "系统综述 · 剂量反应元回归",
        finding: "67 项研究、2,058 人：每周组数越多，增肌与力量收益越大，但边际收益递减；每周容量相等时，训练频率对肌肥大的独立影响可忽略，对力量仍有小幅、递减的独立收益。",
        application: "先把每肌群每周总组数做够，再决定每周练几天。每周 3 练把容量集中也能增肌；想提升力量，优先让每个肌群每周练 2 次。",
        citation: "Pelland JC, Remmert JF, Robinson ZP, Hinson SR, Zourdos MC. The Resistance Training Dose Response: Meta-Regressions Exploring the Effects of Weekly Volume and Frequency on Muscle Hypertrophy and Strength Gains. Sports Med. 2026;56(2):481–505.",
        link: "https://pubmed.ncbi.nlm.nih.gov/41343037/",
        pmid: "41343037"
    )

    /// 2023 年贝叶斯网络荟萃：不同负荷/组数/频率组合的排名。
    static let currier2023 = EvidenceReference(
        id: "currier2023",
        tag: "Currier 2023",
        source: "系统综述 · 贝叶斯网络荟萃",
        finding: "力量网络 178 项 RCT、肌肥大网络 119 项 RCT：所有抗阻处方都优于不训练；力量排名最高的是高负荷 + 多组 + 每周 3 次；肌肥大排名最高的是高负荷 + 多组 + 每周 2 次，但不同处方的增肌效应彼此接近。",
        application: "增肌不必迷信某个“最佳次数区间”，总量与接近力竭更重要；想提升最大力量时，安排 3–6 次的重负荷组（高级阶段主项 5–8 次）。",
        citation: "Currier BS, Mcleod JC, Banfield L, et al. Resistance training prescription for muscle strength and hypertrophy in healthy adults: a systematic review and Bayesian network meta-analysis. Br J Sports Med. 2023;57(18):1211–1220.",
        link: "https://pubmed.ncbi.nlm.nih.gov/37414459/",
        pmid: "37414459"
    )

    /// 2022 年负荷匹配荟萃：负荷主要影响力量，而非增肌。
    static let carvalho2022 = EvidenceReference(
        id: "carvalho2022",
        tag: "Carvalho 2022",
        source: "系统综述 · 荟萃分析",
        finding: "在总容量匹配的条件下，从 <30% 到 ≥80% 1RM 的不同负荷增肌效果相近；但 ≥80% 1RM 对 1RM 力量提升更优，中等负荷优于低负荷。",
        application: "计划以 6–12 次为主、3–15 次为辅；关节不适时可降重量、加次数，但每组要接近力竭；力量目标加入 3–6 次重负荷。",
        citation: "Carvalho L, Moriggi Junior R, Barreira J, Schoenfeld BJ, Orazem J, Barroso R. Muscle hypertrophy and strength gains after resistance training with different volume-matched loads: a systematic review and meta-analysis. Appl Physiol Nutr Metab. 2022;47(4):357–368.",
        link: "https://doi.org/10.1139/apnm-2021-0515",
        pmid: nil
    )

    /// 2024 年组间休息贝叶斯荟萃。
    static let singer2024 = EvidenceReference(
        id: "singer2024",
        tag: "Singer 2024",
        source: "系统综述 · 贝叶斯荟萃",
        finding: "9 项随机试验、19 组测量：组间休息 >60 秒对肌肥大略优；超过 90 秒后未检出明显额外差异，证据不确定性仍较高。",
        application: "大复合动作休 90–180 秒，孤立动作休 60–90 秒；若下一组次数明显下滑，就延长休息，优先保证每组质量。",
        citation: "Singer A, Wolf M, Generoso L, et al. Give it a rest: a systematic review with Bayesian meta-analysis on the effect of inter-set rest interval duration on muscle hypertrophy. Front Sports Act Living. 2024;6:1429789.",
        link: "https://pubmed.ncbi.nlm.nih.gov/39205815/",
        pmid: "39205815"
    )

    /// 2026 年拉长位部分次数荟萃；与全幅度证据一起看更稳妥。
    static let strey2026 = EvidenceReference(
        id: "strey2026",
        tag: "Strey 2026",
        source: "系统综述 · 荟萃分析",
        finding: "8 项研究：在拉长位做部分次数比缩短位部分次数增肌更多（ES 0.283）；但样本量小、研究间差异大，与全幅度的直接比较证据不足，整体结论仍不一致。",
        application: "以全幅度为底线，在拉长位控制 2 秒；拉长位部分次数只作为偶尔的补充，不替代全幅度。",
        citation: "Strey B, Irigoyen A, McMahon G, Pinto RS. Muscle hypertrophy from partial repetition at long vs. short muscle length: A systematic review and meta-analysis. Sport Sci Health. 2026;22:33.",
        link: "https://doi.org/10.1007/s11332-025-01586-5",
        pmid: nil
    )

    /// 2026 年有氧 + 力量并行训练伞状综述。
    static let held2026 = EvidenceReference(
        id: "held2026",
        tag: "Held 2026",
        source: "伞状综述 · 17 篇荟萃",
        finding: "144 项研究、1,492 名健康人：力量 + 有氧并行训练能同时提升有氧能力与力量；与单独力量训练相比，力量、爆发力与肌肥大相当；同次训练先力量后有氧可能更利于力量与增肌，但训练顺序的差异未达显著。",
        application: "减脂或健康目标也保留每周 2–3 次力量训练；有氧另排或放在力量之后，每周累计 150–300 分钟中等强度。",
        citation: "Held S, Wolf L, Rappelt L, et al. Maximizing Adaptations in Concurrent Training: An Umbrella Review of Meta-analyses. Sports Med. 2026;56(6):1489–1512.",
        link: "https://pubmed.ncbi.nlm.nih.gov/41762427/",
        pmid: "41762427"
    )

    /// 现行有氧与肌肉强化活动量的公共健康基线。
    static let who2020 = EvidenceReference(
        id: "who2020",
        tag: "WHO 2020",
        source: "国际指南 · 现行基线",
        finding: "成人每周应完成 150–300 分钟中等强度或 75–150 分钟高强度有氧活动，并每周至少 2 天进行肌肉强化活动。",
        application: "减脂与健康计划把有氧写成 15–30 分钟可执行单元；每周累计 150 分钟起，再按体能增加；所有阶段都保留每周 ≥2 天力量训练。",
        citation: "World Health Organization. WHO Guidelines on Physical Activity and Sedentary Behaviour. Geneva: World Health Organization; 2020.",
        link: "https://www.who.int/publications/i/item/9789240015128",
        pmid: nil
    )

    /// 2025 年热身机制系统综述 + 荟萃回归：温度、主动热身与专项性。
    static let wilson2025 = EvidenceReference(
        id: "wilson2025",
        tag: "Wilson 2025",
        source: "系统综述 · 荟萃回归",
        finding: "33 项研究、921 人：肌肉温度升高提升发力速率相关收缩特性（自主收缩 ES 0.28、诱发收缩 ES 0.65），对最大力量影响不明显；主动热身与被动加温无显著差异；热身任务与正式动作越接近，专项转移越好。",
        application: "热身先做 2 分钟快走 + 1 分钟动态活动，再直接用今日第一个动作做轻重量递增组；把时间花在专项热身上，而不是长时间静态拉伸。",
        citation: "Wilson CJ, Nunes JP, Blazevich AJ. The effect of muscle warm-up on voluntary and evoked force-time parameters: A systematic review and meta-analysis with meta-regression. J Sport Health Sci. 2025:101024.",
        link: "https://doi.org/10.1016/j.jshs.2025.101024",
        pmid: nil
    )

    /// 2026 年抗阻训练热身与再热身范围综述：各阶段的热身剂量。
    static let neves2026 = EvidenceReference(
        id: "neves2026",
        tag: "Neves 2026",
        source: "范围综述 · 19 项研究",
        finding: "抗阻训练前热身可提高腿举与深蹲的 1RM 负荷；中低负荷快速举可优化 40% 1RM 峰值功率；递增强度热身提高 80% 1RM 杠铃速度；45%–90% 1RM 负荷热身增加随后 70%–75% 1RM 的总次数；再热身可改善换项后的深蹲表现。",
        application: "按阶段安排专项热身：新手 40–50% × 10 次 × 2 组；进阶 40%→60%→75–80% 三组递增；高级做到 90% × 1–2 次，换到下一个大复合动作前补 1 组轻重量。",
        citation: "Neves PP, Marques DL, Neiva HP, Alves AR. Acute effects of resistance training warm-up and re-warm-up on dynamic strength performance: a scoping review. J Sci Sport Exerc. 2026. Published online January 19, 2026.",
        link: "https://doi.org/10.1007/s42978-025-00361-9",
        pmid: nil
    )

    /// 2025 年超重/肥胖人群减重期间抗阻训练系统综述与荟萃。
    static let binmahfoz2025 = EvidenceReference(
        id: "binmahfoz2025",
        tag: "Binmahfoz 2025",
        source: "系统综述 · 荟萃分析 · 25 项 RCT",
        finding: "BMI ≥25 的成人在饮食减重期间加入抗阻训练：体重差异不显著，但保住去脂体重（SMD 0.40）、脂肪量下降更多（SMD −0.36）、力量提升更大；对糖脂代谢等其他指标未见额外影响。",
        application: "BMI 24 以上不减力量训练：每周 2–3 次全身力量保住肌肉，力量后加 20–30 分钟低冲击有氧；热量缺口来自饮食，不靠过度加练。",
        citation: "Binmahfoz A, Dighriri A, Gray C, Gray SR. Effect of resistance exercise on body composition, muscle strength and cardiometabolic health during dietary weight loss in people living with overweight or obesity: a systematic review and meta-analysis. BMJ Open Sport Exerc Med. 2025;11(3):e002363.",
        link: "https://doi.org/10.1136/bmjsem-2024-002363",
        pmid: nil
    )

    /// 2001 年最大心率预测荟萃回归：208 − 0.7 × 年龄。
    static let tanaka2001 = EvidenceReference(
        id: "tanaka2001",
        tag: "Tanaka 2001",
        source: "荟萃分析 · 最大心率预测",
        finding: "汇总 351 项研究、18,712 名成人：最大心率随年龄下降，208 − 0.7 × 年龄比传统的 220 − 年龄更准确，预测误差更小。",
        application: "男性最大心率（HRmax）按 208 − 0.7 × 年龄估算；它只是估算值（误差约 ±10 次/分），实际训练还要结合体感、谈话测试与医生意见。",
        citation: "Tanaka H, Monahan KD, Seals DR. Age-predicted maximal heart rate revisited. J Am Coll Cardiol. 2001;37(1):153–156.",
        link: "https://pubmed.ncbi.nlm.nih.gov/11153730/",
        pmid: "11153730"
    )

    /// 2010 年女性最大心率：206 − 0.88 × 年龄。
    static let gulati2010 = EvidenceReference(
        id: "gulati2010",
        tag: "Gulati 2010",
        source: "队列研究 · 5,437 名女性",
        finding: "5,437 名无症状女性完成症状限制性平板运动试验：平均峰值心率 = 206 − 0.88 × 年龄，低于 220 − 年龄，传统公式会高估女性最大心率。",
        application: "女性的最大心率按 206 − 0.88 × 年龄估算，心率安全上限与训练区间随之计算，避免按男性公式把强度估高。",
        citation: "Gulati M, Shaw LJ, Thisted RA, Black HR, Bairey Merz CN, Arnsdorf MF. Heart rate response to exercise stress testing in asymptomatic women: the St. James Women Take Heart Project. Circulation. 2010;122(2):130–137.",
        link: "https://pubmed.ncbi.nlm.nih.gov/20585008/",
        pmid: "20585008"
    )

    /// 2008 年肥胖人群运动强度处方：%HRmax 与 %VO2R 的关系。
    static let pinet2008 = EvidenceReference(
        id: "pinet2008",
        tag: "Pinet 2008",
        source: "运动试验研究 · 68 名超重/肥胖成人",
        finding: "按 BMI 分三组（30.5 / 34.3 / 40.2）：%HRmax 与 %VO2R、%VO2peak 的关系不受肥胖程度影响，但 %HRR 与 %VO2peak 的关系受肥胖程度影响（约 15% 变异），静息心率解释 28–37% 变异。",
        application: "超重/肥胖者用 %HRmax 估算强度上限时更保守：BMI 24–27.9 上限 −3 bpm、≥28 上限 −5 bpm，并从低强度逐步增加；不直接套用健康体重人群的区间。",
        citation: "Pinet BM, Prud'homme D, Gallant CA, Boulay P. Exercise intensity prescription in obese individuals. Obesity (Silver Spring). 2008;16(9):2088–2095.",
        link: "https://pubmed.ncbi.nlm.nih.gov/18483474/",
        pmid: "18483474"
    )

    static let all: [EvidenceReference] = [
        acsm2026, pelland2026, currier2023, carvalho2022,
        singer2024, strey2026, held2026, who2020,
        wilson2025, neves2026, binmahfoz2025,
        tanaka2001, gulati2010, pinet2008
    ]

    static func ref(_ id: String) -> EvidenceReference? {
        all.first { $0.id == id }
    }

    static func tags(for ids: [String]) -> String {
        ids.compactMap { ref($0)?.tag }.joined(separator: " · ")
    }
}

// MARK: - 训练阶段与 BMI 分级

/// 系统内置的三阶段：新手 / 进阶 / 高级。
/// 阶段决定容量、次数、组间休息与动作难度；BMI 分级在此基础上调整次数、休息、动作选择与有氧。
enum TrainingLevel: String, CaseIterable, Identifiable {
    case beginner = "新手"
    case intermediate = "进阶"
    case advanced = "高级"

    var id: String { rawValue }

    var weeklyText: String {
        switch self {
        case .beginner: return "每周 2–3 次 · 全身 A / B / C"
        case .intermediate: return "每周 3–4 次 · 全身 A / B / C"
        case .advanced: return "每周 4–6 次 · A / B / C + 弱项补练"
        }
    }

    var prescription: String {
        switch self {
        case .beginner: return "每动作 2 组 × 8–12 次 · RIR 2–3 · 组间 60–90 秒"
        case .intermediate: return "每动作 3–4 组 × 8–12 次 · RIR 1–2 · 组间 90–120 秒"
        case .advanced: return "主项 4–5 组 × 5–8 次 · 辅助 3–4 组 × 10–15 次 · RIR 1–2 · 组间 120–180 秒"
        }
    }

    var detail: String {
        switch self {
        case .beginner:
            return "刚开始系统训练或停练 6 个月以上：先用器械、自重和轻哑铃学动作，每肌群每周 4–8 组起步，2–4 周后加到 3 组。"
        case .intermediate:
            return "能稳定训练 6 个月以上、主要动作动作模式熟练：每肌群每周约 10–16 组，可在杠铃复合动作上渐进超负荷。"
        case .advanced:
            return "训练 2 年以上、恢复与动作控制稳定：每肌群每周约 14–20 组，主项偏重负荷、辅助补容量，每 4–6 周安排 1 周减量。"
        }
    }

    /// 该阶段每肌群每周的建议组数
    var weeklySetRange: String {
        switch self {
        case .beginner: return "4–8 组/肌群/周（2 组起步）"
        case .intermediate: return "10–16 组/肌群/周"
        case .advanced: return "14–20 组/肌群/周"
        }
    }
}

/// 中国成人 BMI 分级（WS/T 428-2013）：<18.5 偏瘦、18.5–23.9 正常、24.0–27.9 超重、≥28.0 肥胖。
enum BMICategory: String, CaseIterable, Identifiable {
    case underweight = "偏瘦"
    case normal = "正常"
    case overweight = "超重"
    case obese = "肥胖"

    var id: String { rawValue }

    init(bmi: Double) {
        switch bmi {
        case ..<18.5: self = .underweight
        case ..<24.0: self = .normal
        case ..<28.0: self = .overweight
        default: self = .obese
        }
    }

    var rangeText: String {
        switch self {
        case .underweight: return "< 18.5"
        case .normal: return "18.5–23.9"
        case .overweight: return "24.0–27.9"
        case .obese: return "≥ 28.0"
        }
    }

    var adjustment: String {
        switch self {
        case .underweight:
            return "以力量与增肌为主：组间休息略延长，不做减脂有氧，只保留 10 分钟轻松散步；配合足量主食和蛋白质。"
        case .normal:
            return "按当前阶段的原始处方执行，力量后按需安排 15–20 分钟中等强度有氧。"
        case .overweight:
            return "每组次数 +2、组间略缩短，力量后加 20–25 分钟快走 / 单车等低冲击有氧，保护膝踝。"
        case .obese:
            return "动作换成腿举、器械等低冲击版本，每组次数 +2、组间略缩短；力量后做 25–30 分钟低冲击有氧，避免跑跳，慢性病请先咨询医生。"
        }
    }
}

// MARK: - 今日训练计划（循证生成）

struct PlanExerciseDose: Identifiable, Hashable {
    let exerciseID: String
    let sets: Int
    let reps: Int
    /// 次数单位：次 / 次/侧 / 秒
    let unit: String
    let rest: String
    let note: String

    var id: String { exerciseID }
    var doseText: String { "\(sets) 组 × \(reps) \(unit)" }
}

struct PlanCardioDose: Hashable {
    let exerciseName: String
    let durationText: String
    let note: String
}

struct WarmupStep: Identifiable, Hashable {
    let id: String
    /// 一般热身 / 动态活动 / 专项热身
    let phase: String
    let title: String
    let detail: String
    let seconds: Int
    let loadText: String
}

struct DailyPlan: Identifiable {
    let id: String
    let title: String
    let focus: String
    let subtitle: String
    let items: [PlanExerciseDose]
    let cardio: PlanCardioDose?
    let evidenceIDs: [String]
    let volumeNote: String
    let progressionNote: String
    /// 新手 / 进阶 / 高级
    let level: String
    let bmiValue: Double
    let bmiCategory: String
    /// 计划自带的热身流程：必须从热身开始，再进入正式动作
    let warmup: [WarmupStep]
    let levelNote: String
    let bmiNote: String
    let recommendationReason: String

    var evidenceTags: String { EvidenceBase.tags(for: evidenceIDs) }
    var bmiValueText: String { String(format: "%.1f", bmiValue) }
    var warmupSeconds: Int { warmup.reduce(0) { $0 + $1.seconds } }
    var warmupMinuteText: String { Formatters.mmss(warmupSeconds) }
    var warmupSummary: String { warmup.map { $0.title }.joined(separator: " → ") }
}

/// 按「训练阶段 × BMI 分级」生成每日计划。
/// 阶段结构对应 ACSM 2026、Pelland 2026、Currier 2023、Carvalho 2022、Singer 2024、Held 2026；
/// 热身流程对应 Wilson 2025、Neves 2026；超重 / 肥胖调整对应 Binmahfoz 2025 与 WHO 2020。
enum EvidencePlanner {
    static let commonProgression = "同一动作连续 2 次训练都能做到目标次数上限、且还剩 1–2 次余力，下次加 2.5–5% 重量或加 1–2 次；动作变形就降重。不必每组力竭。"

    static func today(for profile: UserProfile, date: Date = Date()) -> DailyPlan {
        let level = profile.level
        let bmi = BMICategory(bmi: profile.bmi)
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 0
        let base = basePlan(level: level, rotation: day % 3)
        return apply(base: base, level: level, bmi: bmi, bmiValue: profile.bmi)
    }

    /// 今日计划（含用户自定义每周计划）：启用「我的每周计划」且今天有动作时，
    /// 直接用用户自己的动作/组数/次数；今天休息日则回落到系统循证推荐。
    static func today(for profile: UserProfile, myPlan: MyPlan, date: Date = Date()) -> DailyPlan {
        if myPlan.on {
            let items = myPlan.todayItems(date)
            if !items.isEmpty {
                return userPlan(from: myPlan, items: items, profile: profile, date: date)
            }
        }
        return today(for: profile, date: date)
    }

    /// 把「我的每周计划」今天的条目转成 DailyPlan：保留用户的动作、组数与次数；
    /// 热身仍由系统按阶段自动安排，有氧按 BMI 给出建议。
    private static func userPlan(from myPlan: MyPlan, items: [PlanItem], profile: UserProfile, date: Date) -> DailyPlan {
        let level = profile.level
        let bmi = BMICategory(bmi: profile.bmi)
        let bmiText = String(format: "%.1f", profile.bmi)
        let rest: String
        switch level {
        case .beginner: rest = "60–90 秒"
        case .intermediate: rest = "90–120 秒"
        case .advanced: rest = "120–180 秒"
        }
        let doses: [PlanExerciseDose] = items.compactMap { item in
            guard let ex = ExerciseLibrary.byID(item.exerciseID) else { return nil }
            return PlanExerciseDose(exerciseID: ex.id,
                                    sets: max(1, item.sets),
                                    reps: max(1, item.reps),
                                    unit: "次",
                                    rest: rest,
                                    note: ex.cueList.first ?? ex.cue)
        }
        let firstExercise = doses.first.flatMap { ExerciseLibrary.byID($0.exerciseID)?.name } ?? "今日第一个动作"
        let steps = warmup(level: level, firstExercise: firstExercise, bmi: bmi)
        let cardio = cardioDose(level: level, bmi: bmi)
        let idx = MyPlan.dayIndex(for: date)
        let dayTitle = myPlan.days.indices.contains(idx)
            ? myPlan.days[idx].title.trimmingCharacters(in: .whitespaces) : ""
        let title = dayTitle.isEmpty ? "我的计划 · 今日训练" : "我的计划 · \(dayTitle)"
        let totalSets = doses.reduce(0) { $0 + $1.sets }
        let warmupTotal = steps.reduce(0) { $0 + $1.seconds }
        return DailyPlan(
            id: "myplan-\(Int(date.timeIntervalSince1970 / 86400))-\(doses.count)-\(totalSets)",
            title: title,
            focus: "按你的每周计划",
            subtitle: "已启用「我的每周计划」：今天 \(doses.count) 个动作、共 \(totalSets) 组，组数与次数以你设置的为准；先完成热身再开始。",
            items: doses,
            cardio: cardio,
            evidenceIDs: evidenceIDs(level: level, bmi: bmi),
            volumeNote: "自定义计划：\(doses.count) 个动作 · \(totalSets) 组（按你填写的组数 × 次数执行）",
            progressionNote: "动作、组数、次数都照「我的每周计划」执行；重量以动作标准、保留 1–2 次余力为准，不必每组力竭。",
            level: level.rawValue,
            bmiValue: profile.bmi,
            bmiCategory: bmi.rawValue,
            warmup: steps,
            levelNote: "当前阶段：\(level.rawValue)。热身由系统按阶段自动安排。",
            bmiNote: bmiNote(bmi, bmiText: bmiText),
            recommendationReason: "今日计划来自「我的每周计划」：\(title)，共 \(doses.count) 个动作；先热身 \(Formatters.mmss(warmupTotal)) 再开始。"
        )
    }

    // MARK: - 三阶段基础计划

    private struct BasePlan {
        let id: String
        let title: String
        let focus: String
        let subtitle: String
        let items: [PlanExerciseDose]
    }

    private static func basePlan(level: TrainingLevel, rotation: Int) -> BasePlan {
        switch level {
        case .beginner: return beginnerPlan(rotation)
        case .intermediate: return intermediatePlan(rotation)
        case .advanced: return advancedPlan(rotation)
        }
    }

    // MARK: 新手：每周 2–3 次全身，2 组 × 8–12 次，RIR 2–3

    private static func beginnerPlan(_ i: Int) -> BasePlan {
        let subtitle = "每周任选 2–3 天完成 A / B / C，其余日快走或休息；每个动作 2 组起步，2–4 周后加到 3 组。"
        switch i {
        case 0:
            return BasePlan(
                id: "beginner-A", title: "新手 · 全身 A", focus: "腿 · 胸 · 背 · 核心",
                subtitle: subtitle,
                items: [
                    p("高脚杯深蹲", 2, 10, rest: "90–120 秒", note: "双手抱一只哑铃于胸前；挺胸下蹲至大腿近水平，膝盖对脚尖"),
                    p("上斜俯卧撑", 2, 8, rest: "60–90 秒", note: "手撑高台，头-背-臀-踝成直线，肘约 45°；做不动可换器械推胸"),
                    p("坐姿绳索划船", 2, 12, rest: "60–90 秒", note: "挺胸沉肩，拉向肚脐，夹背停 1 秒"),
                    p("哑铃推肩", 2, 10, rest: "60–90 秒", note: "轻重量，手肘略在肩前；核心收紧，腰不反弓"),
                    p("臀桥", 2, 12, rest: "60–90 秒", note: "顶点夹臀停 1 秒，不塌腰"),
                    p("鸟狗", 2, 10, unit: "次/侧", rest: "45–60 秒", note: "对侧手脚伸直，骨盆保持水平不晃")
                ]
            )
        case 1:
            return BasePlan(
                id: "beginner-B", title: "新手 · 全身 B", focus: "腿 · 胸 · 背 · 肩 · 手臂",
                subtitle: subtitle,
                items: [
                    p("腿举", 2, 10, rest: "90–120 秒", note: "背臀贴垫，脚掌踩实，膝盖对脚尖，不锁膝"),
                    p("器械推胸", 2, 10, rest: "60–90 秒", note: "握把与胸同高，肩胛贴稳靠垫，推起不锁肘"),
                    p("高位下拉", 2, 10, rest: "60–90 秒", note: "先沉肩，再拉至锁骨，肘向下向后"),
                    p("哑铃侧平举", 2, 12, rest: "60 秒", note: "轻重量，肘领先，抬至肩高，不耸肩"),
                    p("死虫", 2, 10, unit: "次/侧", rest: "45–60 秒", note: "腰贴地，对侧手脚缓慢伸放"),
                    p("哑铃弯举", 2, 12, rest: "60 秒", note: "大臂贴身，慢放 2 秒，不晃身体")
                ]
            )
        default:
            return BasePlan(
                id: "beginner-C", title: "新手 · 全身 C", focus: "腿 · 臀 · 肩 · 背 · 核心",
                subtitle: subtitle,
                items: [
                    p("徒手深蹲", 2, 12, rest: "60–90 秒", note: "慢蹲慢起，膝盖对脚尖；可扶椅背保持平衡"),
                    p("器械推肩", 2, 10, rest: "60–90 秒", note: "背贴靠垫，推起不锁肘，不耸肩"),
                    p("单臂哑铃划船", 2, 10, unit: "次/侧", rest: "60–90 秒", note: "一手撑凳，背部平直，肘贴身拉向髋部"),
                    p("髋外展", 2, 12, rest: "60 秒", note: "骨盆稳定，不借身体晃动"),
                    p("卷腹", 2, 12, rest: "45–60 秒", note: "收腹卷起，不抱头硬拉，腰部贴地"),
                    p("弹力带推胸", 2, 12, rest: "60 秒", note: "弹力带绕背，推起不锁肘，慢放回位")
                ]
            )
        }
    }

    // MARK: 进阶：每周 3–4 次全身，3–4 组 × 8–12 次，每肌群约 10–16 组/周

    private static func intermediatePlan(_ i: Int) -> BasePlan {
        let subtitle = "每周任选 3–4 天完成 A / B / C，其余日休息或快走；复合动作放最前，每肌群每周约 10–16 组。"
        switch i {
        case 0:
            return BasePlan(
                id: "intermediate-A", title: "进阶 · 全身 A", focus: "腿 · 胸 · 背",
                subtitle: subtitle,
                items: [
                    p("杠铃深蹲", 4, 8, rest: "120–180 秒", note: "复合主项放最前；全幅度，膝盖对脚尖"),
                    p("平板杠铃卧推", 4, 8, rest: "120–180 秒", note: "肩胛后缩贴凳；下放至轻触胸，全幅度"),
                    p("坐姿绳索划船", 4, 10, rest: "90–120 秒", note: "拉向肚脐，顶点夹背停 1 秒"),
                    p("哑铃推肩", 3, 10, rest: "90–120 秒", note: "肘略在肩前，核心收紧，腰不反弓"),
                    p("罗马尼亚硬拉", 3, 10, rest: "90–120 秒", note: "屈髋后推，拉长位控制 2 秒"),
                    p("绳索下压", 3, 12, rest: "60–90 秒", note: "大臂贴身，顶端停 1 秒")
                ]
            )
        case 1:
            return BasePlan(
                id: "intermediate-B", title: "进阶 · 全身 B", focus: "腿 · 背 · 胸",
                subtitle: subtitle,
                items: [
                    p("罗马尼亚硬拉", 4, 8, rest: "120–180 秒", note: "屈髋主导；背平直，杠贴腿"),
                    p("上斜哑铃卧推", 4, 8, rest: "120–180 秒", note: "凳背 30–45°；下放至上胸，全幅度"),
                    p("高位下拉", 4, 10, rest: "90–120 秒", note: "先沉肩再拉至锁骨；不拉到颈后"),
                    p("腿举", 3, 10, rest: "90–120 秒", note: "背臀贴垫，膝盖不内扣"),
                    p("哑铃侧平举", 3, 12, rest: "60–90 秒", note: "肘领先，抬至肩高，不耸肩"),
                    p("哑铃弯举", 3, 12, rest: "60–90 秒", note: "大臂贴身，慢放 2 秒")
                ]
            )
        default:
            return BasePlan(
                id: "intermediate-C", title: "进阶 · 全身 C", focus: "腿 · 背 · 胸 · 核心",
                subtitle: subtitle,
                items: [
                    p("腿举", 4, 10, rest: "120–180 秒", note: "复合主项；下放至约 90°，推起不锁膝"),
                    p("引体向上", 4, 8, rest: "120–180 秒", note: "先沉肩，胸口找杠；做不了改用辅助引体向上"),
                    p("器械推胸", 4, 10, rest: "90–120 秒", note: "握把与胸同高，推起不锁肘"),
                    p("单臂哑铃划船", 3, 10, unit: "次/侧", rest: "90–120 秒", note: "肘贴身拉向髋部，不转体"),
                    p("杠铃臀推", 3, 10, rest: "90–120 秒", note: "顶点夹臀 1 秒，不塌腰"),
                    p("健腹轮", 3, 10, rest: "60–90 秒", note: "腰不塌，幅度由小到大")
                ]
            )
        }
    }

    // MARK: 高级：每周 4–6 次，主项 4–5 组 × 5–8 次、辅助 3–4 组 × 10–15 次，每肌群约 14–20 组/周

    private static func advancedPlan(_ i: Int) -> BasePlan {
        let subtitle = "每周 4–6 练：A / B / C 轮换并补 1 次弱项或专项日，其余日低强度恢复；每肌群每周约 14–20 组。"
        switch i {
        case 0:
            return BasePlan(
                id: "advanced-A", title: "高级 · 全身 A（重负荷）", focus: "腿 · 胸 · 背 · 肩",
                subtitle: subtitle,
                items: [
                    p("杠铃深蹲", 5, 5, rest: "150–180 秒", note: "主项；保留 1–2 次余力，全幅度，膝盖对脚尖"),
                    p("平板杠铃卧推", 4, 6, rest: "150–180 秒", note: "复合主项；肩胛贴凳，下放至轻触胸"),
                    p("杠铃划船", 4, 8, rest: "120–150 秒", note: "屈髋俯身背挺直，杠贴身拉向腹部"),
                    p("站姿杠铃推举", 4, 6, rest: "120–150 秒", note: "核心收紧，推起过头不后仰借力"),
                    p("罗马尼亚硬拉", 4, 8, rest: "120–180 秒", note: "屈髋后推，拉长位控制 2 秒"),
                    p("引体向上", 4, 8, rest: "120–150 秒", note: "先沉肩，胸口找杠；可用辅助引体或负重"),
                    p("绳索下压", 3, 12, rest: "60–90 秒", note: "大臂贴身，顶端停 1 秒")
                ]
            )
        case 1:
            return BasePlan(
                id: "advanced-B", title: "高级 · 全身 B（后链主导）", focus: "背 · 胸 · 腿 · 肩",
                subtitle: subtitle,
                items: [
                    p("传统硬拉", 4, 5, rest: "180 秒", note: "杠贴小腿，背保持中立，蹬地站起；保留 1–2 次余力"),
                    p("上斜杠铃卧推", 4, 6, rest: "150–180 秒", note: "凳背 30–45°，下放至上胸，全幅度"),
                    p("高位下拉", 4, 10, rest: "90–120 秒", note: "先沉肩，拉至锁骨，慢放还原"),
                    p("腿举", 4, 10, rest: "120–180 秒", note: "下放至约 90°，推起不锁膝"),
                    p("哑铃推肩", 4, 8, rest: "90–120 秒", note: "肘略在肩前，核心收紧，腰不反弓"),
                    p("面拉", 3, 15, rest: "60–90 秒", note: "拉向面部，肘高于手，夹紧肩胛"),
                    p("哑铃弯举", 3, 12, rest: "60–90 秒", note: "大臂贴身，慢放 2 秒")
                ]
            )
        default:
            return BasePlan(
                id: "advanced-C", title: "高级 · 全身 C（容量补充）", focus: "腿 · 胸 · 背 · 核心",
                subtitle: subtitle,
                items: [
                    p("前蹲", 4, 8, rest: "150–180 秒", note: "杠置于锁骨前，肘抬高，躯干直立下蹲"),
                    p("器械推胸", 4, 10, rest: "90–120 秒", note: "握把与胸同高，推起不锁肘，慢放"),
                    p("单臂哑铃划船", 4, 10, unit: "次/侧", rest: "90–120 秒", note: "肘贴身拉向髋部，不转体"),
                    p("保加利亚分腿蹲", 4, 8, unit: "次/侧", rest: "90–120 秒", note: "后脚放凳，前脚踩实，躯干略前倾"),
                    p("杠铃臀推", 4, 8, rest: "90–120 秒", note: "顶点夹臀 1 秒，不塌腰"),
                    p("健腹轮", 4, 10, rest: "60–90 秒", note: "腰不塌，幅度由小到大"),
                    p("哑铃侧平举", 4, 12, rest: "60–90 秒", note: "肘领先，抬至肩高，慢放不耸肩")
                ]
            )
        }
    }

    // MARK: - 按 BMI 调整（阶段 × BMI 综合推荐）

    private static func apply(base: BasePlan, level: TrainingLevel, bmi: BMICategory, bmiValue: Double) -> DailyPlan {
        var items = base.items
        if bmi == .obese {
            items = lowImpactFriendly(items)
        }
        items = items.map { adjustDose($0, bmi: bmi) }

        let bmiText = String(format: "%.1f", bmiValue)
        let firstExercise = items.first.flatMap { ExerciseLibrary.byID($0.exerciseID)?.name } ?? "今日第一个动作"
        let steps = warmup(level: level, firstExercise: firstExercise, bmi: bmi)
        let cardio = cardioDose(level: level, bmi: bmi)
        let levelNote = levelNote(level)
        let bmiNote = bmiNote(bmi, bmiText: bmiText)
        let warmupTotal = steps.reduce(0) { $0 + $1.seconds }

        return DailyPlan(
            id: "\(base.id)-\(level.rawValue)-\(bmi.rawValue)",
            title: base.title,
            focus: base.focus,
            subtitle: base.subtitle,
            items: items,
            cardio: cardio,
            evidenceIDs: evidenceIDs(level: level, bmi: bmi),
            volumeNote: "\(levelNote) \(bmiNote)",
            progressionNote: progression(level: level),
            level: level.rawValue,
            bmiValue: bmiValue,
            bmiCategory: bmi.rawValue,
            warmup: steps,
            levelNote: levelNote,
            bmiNote: bmiNote,
            recommendationReason: "系统按「\(level.rawValue)」阶段 × BMI \(bmiText)（\(bmi.rawValue)）综合推荐：先热身 \(Formatters.mmss(warmupTotal))，再开始 \(items.count) 个动作。"
        )
    }

    private static func levelNote(_ level: TrainingLevel) -> String {
        switch level {
        case .beginner:
            return "新手：每周 2–3 次全身 A / B / C，每动作 2 组 × 8–12 次，RIR 2–3；先用轻重量把动作做标准，2–4 周后每动作加到 3 组。"
        case .intermediate:
            return "进阶：每周 3–4 次，每动作 3–4 组 × 8–12 次，RIR 1–2；每肌群每周约 10–16 组，复合动作放最前。"
        case .advanced:
            return "高级：每周 4–6 次，主项 4–5 组 × 5–8 次、辅助 3–4 组 × 10–15 次，RIR 1–2；每肌群每周约 14–20 组，每 4–6 周减量 1 周。"
        }
    }

    private static func bmiNote(_ bmi: BMICategory, bmiText: String) -> String {
        switch bmi {
        case .underweight:
            return "BMI \(bmiText)（偏瘦）：以力量训练与足量能量、蛋白质摄入为主；组间休息略延长，不做减脂有氧，只保留 10 分钟轻松散步。若体重持续下降或食欲差，先排查健康原因。"
        case .normal:
            return "BMI \(bmiText)（正常）：按当前阶段处方执行；力量后或另日安排 15–20 分钟中等强度有氧，每周累计 150 分钟起。"
        case .overweight:
            return "BMI \(bmiText)（超重）：每组次数 +2、组间略缩短；力量后加 20–25 分钟快走或单车等低冲击有氧，少跑跳，保护膝踝，每周累计 150–300 分钟中等强度有氧。"
        case .obese:
            return "BMI \(bmiText)（肥胖）：已把深蹲、硬拉、引体等换成腿举与器械等低冲击动作，每组次数 +2、组间略缩短；力量后做 25–30 分钟低冲击有氧，避免跑跳；如有慢性病请先咨询医生。"
        }
    }

    private static func progression(level: TrainingLevel) -> String {
        switch level {
        case .beginner:
            return "同一动作连续 2 次训练都能以标准动作完成目标次数上限、且还剩 2 次余力：下次加 1–2 次或 2.5 kg；4 周后把每个动作加到 3 组。"
        case .intermediate:
            return commonProgression
        case .advanced:
            return "主项连续 2 次达到目标次数上限且 RIR ≥2，下次加 2.5–5%；每 4–6 周安排 1 周减量（组数减半、重量降 10–20%），再重新累积。"
        }
    }

    private static func evidenceIDs(level: TrainingLevel, bmi: BMICategory) -> [String] {
        var ids = ["acsm2026", "pelland2026", "singer2024", "who2020", "wilson2025", "neves2026"]
        switch level {
        case .beginner:
            break
        case .intermediate:
            ids.append(contentsOf: ["currier2023", "carvalho2022"])
        case .advanced:
            ids.append(contentsOf: ["currier2023", "carvalho2022", "held2026", "strey2026"])
        }
        if bmi == .overweight || bmi == .obese {
            ids.append("binmahfoz2025")
        }
        return ids
    }

    /// 偏瘦：组间休息略延长，集中力量训练
    /// 超重 / 肥胖：次数略增、组间略缩短，提高能量消耗
    private static func adjustDose(_ d: PlanExerciseDose, bmi: BMICategory) -> PlanExerciseDose {
        let sets = d.sets
        var reps = d.reps
        var rest = d.rest
        let timed = d.unit == "秒"

        switch bmi {
        case .underweight:
            rest = lengthenRest(rest)
        case .normal:
            break
        case .overweight, .obese:
            reps = timed ? reps + 5 : reps + 2
            rest = shortenRest(rest)
        }
        return PlanExerciseDose(exerciseID: d.exerciseID, sets: sets, reps: reps,
                                unit: d.unit, rest: rest, note: d.note)
    }

    private static func shortenRest(_ rest: String) -> String {
        switch rest {
        case "180 秒": return "150 秒"
        case "150–180 秒": return "120–150 秒"
        case "120–180 秒": return "90–120 秒"
        case "120–150 秒": return "90–120 秒"
        case "90–120 秒": return "60–90 秒"
        case "60–90 秒": return "45–60 秒"
        case "60 秒": return "45 秒"
        default: return rest
        }
    }

    private static func lengthenRest(_ rest: String) -> String {
        switch rest {
        case "45 秒": return "60 秒"
        case "45–60 秒": return "60–90 秒"
        case "60 秒": return "60–90 秒"
        case "60–90 秒": return "90–120 秒"
        case "90–120 秒": return "120–180 秒"
        default: return rest
        }
    }

    /// 肥胖时替换为对膝踝更友好的低冲击动作；若目标动作已在计划里则换下一个候选，避免重复。
    private static let lowImpactSwaps: [String: [String]] = [
        "杠铃深蹲": ["腿举"],
        "前蹲": ["腿举"],
        "高脚杯深蹲": ["腿举", "哈克深蹲"],
        "徒手深蹲": ["腿举", "哈克深蹲"],
        "传统硬拉": ["俯卧腿弯举", "坐姿腿弯举"],
        "罗马尼亚硬拉": ["俯卧腿弯举", "坐姿腿弯举"],
        "保加利亚分腿蹲": ["腿屈伸", "坐姿腿弯举"],
        "引体向上": ["高位下拉", "辅助引体向上"],
        "杠铃划船": ["器械划船", "坐姿绳索划船"],
        "单臂哑铃划船": ["器械划船", "单臂绳索划船"],
        "哑铃推肩": ["器械推肩", "史密斯推肩"],
        "站姿杠铃推举": ["器械推肩", "史密斯推肩"],
        "哑铃侧平举": ["器械侧平举"],
        "上斜俯卧撑": ["器械推胸", "弹力带推胸"],
        "健腹轮": ["死虫", "卷腹"]
    ]

    private static func lowImpactFriendly(_ items: [PlanExerciseDose]) -> [PlanExerciseDose] {
        var used = Set(items.compactMap { ExerciseLibrary.byID($0.exerciseID)?.name })
        return items.map { dose in
            guard let ex = ExerciseLibrary.byID(dose.exerciseID),
                  let candidates = lowImpactSwaps[ex.name] else { return dose }
            used.remove(ex.name)
            guard let targetName = candidates.first(where: { !used.contains($0) }),
                  let target = ExerciseLibrary.byName(targetName) else {
                used.insert(ex.name)
                return dose
            }
            used.insert(targetName)
            return PlanExerciseDose(exerciseID: target.id, sets: dose.sets, reps: dose.reps,
                                    unit: dose.unit, rest: dose.rest, note: dose.note)
        }
    }

    // MARK: - 计划内置热身（无热身不开始）

    private static func warmup(level: TrainingLevel, firstExercise: String, bmi: BMICategory) -> [WarmupStep] {
        let generalTitle = bmi == .obese ? "椭圆机 / 固定单车低速 2 分钟" : "快走或原地踏步 2 分钟"
        var steps: [WarmupStep] = [
            WarmupStep(
                id: "general", phase: "一般热身",
                title: generalTitle,
                detail: "心率微升、微微出汗，关节开始发热；不做长时间静态拉伸。",
                seconds: 120, loadText: "2 分钟"
            ),
            WarmupStep(
                id: "mobility", phase: "动态活动",
                title: "动态活动 1 分钟",
                detail: "手臂绕环、髋部绕环、动态弓步、踝关节绕环 各约 10 次。",
                seconds: 60, loadText: "1 分钟"
            )
        ]
        switch level {
        case .beginner:
            steps.append(WarmupStep(
                id: "specific", phase: "专项热身",
                title: "\(firstExercise) 2 组 × 10 次",
                detail: "用 40–50% 的工作重量做 2 组，每组 10 次，组间休息 30–45 秒；先熟悉轨迹，不追求重量。",
                seconds: 120, loadText: "40–50% × 10 次 × 2 组"
            ))
        case .intermediate:
            steps.append(WarmupStep(
                id: "specific", phase: "专项热身",
                title: "\(firstExercise) 递增 3 组",
                detail: "40% × 8 次 → 60% × 6 次 → 75–80% × 3 次，组间休息 30–60 秒；用第一个动作本身做专项热身。",
                seconds: 150, loadText: "40% × 8 → 60% × 6 → 80% × 3"
            ))
        case .advanced:
            steps.append(WarmupStep(
                id: "specific", phase: "专项热身",
                title: "\(firstExercise) 递增 4 组",
                detail: "40% × 8 次 → 60% × 5 次 → 80% × 3 次 → 90% × 1–2 次；换到下一个大复合动作前再补 1 组轻重量热身。",
                seconds: 180, loadText: "40% × 8 → 60% × 5 → 80% × 3 → 90% × 1–2"
            ))
        }
        return steps
    }

    // MARK: - 有氧处方（随 BMI 分级变化）

    private static func cardioDose(level: TrainingLevel, bmi: BMICategory) -> PlanCardioDose? {
        switch bmi {
        case .underweight:
            return PlanCardioDose(
                exerciseName: "快走", durationText: "10 分钟 · 轻松（可选）",
                note: "BMI <18.5（偏瘦）：有氧不列为重点，避免大量消耗；把能量留给力量训练与恢复，配合足量主食和蛋白质。"
            )
        case .normal:
            switch level {
            case .beginner:
                return PlanCardioDose(
                    exerciseName: "快走", durationText: "15–20 分钟 · 中等强度（可选）",
                    note: "力量后或另日快走 15–20 分钟；每周累计 150 分钟中等强度有氧为健康基线（WHO 2020）。"
                )
            case .intermediate:
                return PlanCardioDose(
                    exerciseName: "快走", durationText: "20 分钟 · 中等强度（可选）",
                    note: "放在力量后或另日；每周累计 150–300 分钟中等强度有氧（能说短句）。"
                )
            case .advanced:
                return PlanCardioDose(
                    exerciseName: "快走", durationText: "15–20 分钟 · 低强度恢复（可选）",
                    note: "高强度力量周也保留低强度有氧恢复；每周累计 150 分钟中等强度有氧起。"
                )
            }
        case .overweight:
            return PlanCardioDose(
                exerciseName: "快走", durationText: "20–25 分钟 · 中等强度 · 低冲击",
                note: "BMI 24.0–27.9（超重）：放在力量后或另日，每周累计 150–300 分钟中等强度有氧；优先快走、椭圆机、单车，少跑跳。"
            )
        case .obese:
            return PlanCardioDose(
                exerciseName: "快走", durationText: "25–30 分钟 · 低冲击 · 中等强度",
                note: "BMI ≥28（肥胖）：只选快走、单车、椭圆机等低冲击有氧，避开跳跃和长距离跑；每周 150–300 分钟，量力递增，如有慢病先咨询医生。"
            )
        }
    }

    // MARK: - 辅助

    private static func p(_ name: String, _ sets: Int, _ reps: Int, unit: String = "次",
                          rest: String, note: String) -> PlanExerciseDose {
        PlanExerciseDose(exerciseID: ExerciseLibrary.byName(name)?.id ?? "missing:\(name)",
                         sets: sets, reps: reps, unit: unit, rest: rest, note: note)
    }
}
