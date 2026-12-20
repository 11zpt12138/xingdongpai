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
        application: "计划把深蹲、卧推、划船等复合动作放前面；每肌群每周排约 10–20 组，分到 2–3 次训练；动作做全幅度，不要求每组力竭。",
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
        application: "增肌不必迷信某个“最佳次数区间”，总量与接近力竭更重要；想提升最大力量时，安排 3–6 次的重负荷组。",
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
        application: "减脂与健康计划把有氧写成 20–25 分钟可执行单元；每周累计 150 分钟起，再按体能增加。",
        citation: "World Health Organization. WHO Guidelines on Physical Activity and Sedentary Behaviour. Geneva: World Health Organization; 2020.",
        link: "https://www.who.int/publications/i/item/9789240015128",
        pmid: nil
    )

    static let all: [EvidenceReference] = [
        acsm2026, pelland2026, currier2023, carvalho2022,
        singer2024, strey2026, held2026, who2020
    ]

    static func ref(_ id: String) -> EvidenceReference? {
        all.first { $0.id == id }
    }

    static func tags(for ids: [String]) -> String {
        ids.compactMap { ref($0)?.tag }.joined(separator: " · ")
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

    var evidenceTags: String { EvidenceBase.tags(for: evidenceIDs) }
}

/// 按目标生成每日计划：增肌 / 塑形 / 减脂 / 健康。
/// 计划结构直接对应 ACSM 2026、Pelland 2026、Carvalho 2022、Singer 2024、Held 2026 的结论。
enum EvidencePlanner {
    static let commonProgression = "同一动作连续 2 次训练都能做到目标次数上限、且还剩 1–2 次余力，下次加 2.5–5% 重量或加 1–2 次；动作变形就降重。不必每组力竭。"

    static func today(for goal: String, date: Date = Date()) -> DailyPlan {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 0
        let index = day % 3
        switch goal {
        case "增肌": return muscle(index)
        case "塑形": return shaping(index)
        case "减脂": return fatLoss(index)
        default: return health(index)
        }
    }

    // MARK: 增肌：全身 A / B / C，每周 3 次，每肌群约 12–18 组/周

    private static func muscle(_ i: Int) -> DailyPlan {
        let evidence = ["acsm2026", "pelland2026", "currier2023", "carvalho2022", "singer2024", "strey2026"]
        let volume = "多数大肌群每周约 10–16 个直接组，复合动作还会给协同肌额外刺激；每周任选 3 天完成 A / B / C，其余日休息或快走。"
        let subtitle = "每周任选 3 天完成 A / B / C，其余日休息或快走；也可在「每周计划」里换成推 / 拉 / 腿。"

        switch i {
        case 0:
            return DailyPlan(
                id: "muscle-A", title: "增肌 · 全身 A", focus: "腿 · 胸 · 背",
                subtitle: subtitle,
                items: [
                    p("杠铃深蹲", 4, 8, rest: "120–180 秒", note: "复合主项放最前；全幅度，膝盖对脚尖"),
                    p("平板杠铃卧推", 4, 8, rest: "120–180 秒", note: "肩胛后缩贴凳；下放至轻触胸，全幅度"),
                    p("坐姿绳索划船", 4, 10, rest: "90–120 秒", note: "拉向肚脐，顶点夹背停 1 秒"),
                    p("哑铃推肩", 3, 10, rest: "90–120 秒", note: "肘略在肩前，核心收紧，腰不反弓"),
                    p("罗马尼亚硬拉", 3, 10, rest: "90–120 秒", note: "屈髋后推，拉长位控制 2 秒"),
                    p("绳索下压", 3, 12, rest: "60–90 秒", note: "大臂贴身，顶端停 1 秒")
                ],
                cardio: nil, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        case 1:
            return DailyPlan(
                id: "muscle-B", title: "增肌 · 全身 B", focus: "腿 · 背 · 胸",
                subtitle: subtitle,
                items: [
                    p("罗马尼亚硬拉", 4, 8, rest: "120–180 秒", note: "屈髋主导；背平直，杠贴腿"),
                    p("上斜哑铃卧推", 4, 8, rest: "120–180 秒", note: "凳背 30–45°；下放至上胸，全幅度"),
                    p("高位下拉", 4, 10, rest: "90–120 秒", note: "先沉肩再拉至锁骨；不拉到颈后"),
                    p("腿举", 3, 10, rest: "90–120 秒", note: "背臀贴垫，膝盖不内扣"),
                    p("哑铃侧平举", 3, 12, rest: "60–90 秒", note: "肘领先，抬至肩高，不耸肩"),
                    p("哑铃弯举", 3, 12, rest: "60–90 秒", note: "大臂贴身，慢放 2 秒")
                ],
                cardio: nil, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        default:
            return DailyPlan(
                id: "muscle-C", title: "增肌 · 全身 C", focus: "腿 · 背 · 胸 · 核心",
                subtitle: subtitle,
                items: [
                    p("腿举", 4, 10, rest: "120–180 秒", note: "复合主项；下放至约 90°，推起不锁膝"),
                    p("引体向上", 4, 8, rest: "120–180 秒", note: "先沉肩，胸口找杠；做不了改用辅助引体向上"),
                    p("器械推胸", 4, 10, rest: "90–120 秒", note: "握把与胸同高，推起不锁肘"),
                    p("单臂哑铃划船", 3, 10, unit: "次/侧", rest: "90–120 秒", note: "肘贴身拉向髋部，不转体"),
                    p("杠铃臀推", 3, 10, rest: "90–120 秒", note: "顶点夹臀 1 秒，不塌腰"),
                    p("健腹轮", 3, 10, rest: "60–90 秒", note: "腰不塌，幅度由小到大")
                ],
                cardio: nil, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        }
    }

    // MARK: 塑形：臀腿 / 上背 / 肩核心重点，每周 3 次 + 可选有氧

    private static func shaping(_ i: Int) -> DailyPlan {
        let evidence = ["acsm2026", "pelland2026", "currier2023", "singer2024", "held2026", "who2020"]
        let volume = "臀腿与肩背为重点，多数肌群每周约 8–16 组，胸与手臂作为辅助；另有氧 15–20 分钟 × 3–5 次，逐步累计到 150 分钟/周。"
        let subtitle = "每周任选 3 天完成 A / B / C；有氧放在力量后或另日，不追求每组力竭。"
        let cardio = PlanCardioDose(exerciseName: "快走", durationText: "15–20 分钟 · 中等强度",
                                    note: "可选；每周累计 150 分钟中等强度有氧作为健康底座，放在力量后或另日。")

        switch i {
        case 0:
            return DailyPlan(
                id: "shaping-A", title: "塑形 · 全身 A", focus: "臀腿 · 背 · 肩",
                subtitle: subtitle,
                items: [
                    p("杠铃臀推", 4, 10, rest: "90–120 秒", note: "臀肌主项；顶点夹臀停 1 秒"),
                    p("高脚杯深蹲", 4, 12, rest: "90–120 秒", note: "挺胸下蹲至大腿近水平，全幅度"),
                    p("高位下拉", 3, 12, rest: "90–120 秒", note: "先沉肩，拉至锁骨"),
                    p("上斜哑铃卧推", 3, 12, rest: "90–120 秒", note: "全幅度，下放至上胸"),
                    p("哑铃侧平举", 3, 15, rest: "60–90 秒", note: "轻重量，慢放 2 秒"),
                    p("死虫", 3, 12, unit: "次/侧", rest: "60–90 秒", note: "腰贴地，对侧手脚慢放")
                ],
                cardio: cardio, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        case 1:
            return DailyPlan(
                id: "shaping-B", title: "塑形 · 全身 B", focus: "臀腿 · 背 · 肩 · 核心",
                subtitle: subtitle,
                items: [
                    p("保加利亚分腿蹲", 4, 10, unit: "次/侧", rest: "90–120 秒", note: "前脚踩实，躯干略前倾"),
                    p("罗马尼亚硬拉", 4, 10, rest: "90–120 秒", note: "臀后推，感受腘绳肌拉长"),
                    p("坐姿绳索划船", 3, 12, rest: "90–120 秒", note: "挺胸沉肩，拉向腹部"),
                    p("器械推肩", 3, 12, rest: "90–120 秒", note: "背贴靠垫，不耸肩"),
                    p("器械推胸", 3, 12, rest: "90–120 秒", note: "推起不锁肘，慢放，全幅度"),
                    p("平板支撑", 3, 45, unit: "秒", rest: "60 秒", note: "头-背-臀-踝成直线，不塌腰")
                ],
                cardio: cardio, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        default:
            return DailyPlan(
                id: "shaping-C", title: "塑形 · 全身 C", focus: "臀腿 · 背 · 肩 · 核心",
                subtitle: subtitle,
                items: [
                    p("杠铃深蹲", 4, 8, rest: "120–180 秒", note: "全幅度；膝盖对脚尖"),
                    p("哑铃箭步蹲", 3, 10, unit: "次/侧", rest: "90–120 秒", note: "前脚跟发力，躯干直立"),
                    p("单臂哑铃划船", 3, 10, unit: "次/侧", rest: "90–120 秒", note: "肘贴身，夹背停 1 秒"),
                    p("哑铃推肩", 3, 12, rest: "90–120 秒", note: "核心收紧，腰不反弓"),
                    p("面拉", 3, 15, rest: "60–90 秒", note: "拉向面部，肘高于手"),
                    p("俯卧撑", 3, 10, rest: "60–90 秒", note: "身体成直线，肘约 45°，全幅度")
                ],
                cardio: cardio, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        }
    }

    // MARK: 减脂：力量保留肌肉 + 中等强度有氧，每周 3 次力量

    private static func fatLoss(_ i: Int) -> DailyPlan {
        let evidence = ["acsm2026", "pelland2026", "singer2024", "held2026", "who2020"]
        let volume = "力量训练用来保留肌肉：每周 3 次全身，每个动作 3 组；有氧累计 150–300 分钟/周。若训练经验较久，可把主项加到 4 组，或直接套用增肌模板。热量缺口来自饮食，不靠无限加练。"
        let subtitle = "每周任选 3 天完成 A / B / C，力量后接 25 分钟中等强度有氧；其余日可散步恢复。"
        let cardio = PlanCardioDose(exerciseName: "快走", durationText: "25 分钟 · 中等强度（能说短句）",
                                    note: "可拆成 10+15 分钟；每周累计 150–300 分钟中等强度有氧，放在力量后或另日。")

        switch i {
        case 0:
            return DailyPlan(
                id: "fatloss-A", title: "减脂 · 全身循环 A", focus: "腿 · 胸 · 背 · 核心",
                subtitle: subtitle,
                items: [
                    p("杠铃深蹲", 3, 10, rest: "90–120 秒", note: "保留 1–2 次余力，动作不飘"),
                    p("俯卧撑", 3, 10, rest: "60–90 秒", note: "身体成直线，肘约 45°"),
                    p("坐姿绳索划船", 3, 12, rest: "60–90 秒", note: "夹背停 1 秒，不耸肩"),
                    p("哑铃推肩", 3, 12, rest: "60–90 秒", note: "轻重量、稳节奏"),
                    p("登山跑", 3, 30, unit: "秒", rest: "45–60 秒", note: "臀不抬高，均匀呼吸")
                ],
                cardio: cardio, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        case 1:
            return DailyPlan(
                id: "fatloss-B", title: "减脂 · 全身循环 B", focus: "腿臀 · 背 · 核心",
                subtitle: subtitle,
                items: [
                    p("罗马尼亚硬拉", 3, 10, rest: "90–120 秒", note: "屈髋后推，背平直"),
                    p("高位下拉", 3, 12, rest: "60–90 秒", note: "沉肩拉至锁骨，慢放"),
                    p("保加利亚分腿蹲", 3, 10, unit: "次/侧", rest: "90–120 秒", note: "前脚踩实，膝盖对脚尖"),
                    p("哑铃侧平举", 3, 15, rest: "45–60 秒", note: "轻重量，肘领先"),
                    p("死虫", 3, 12, unit: "次/侧", rest: "45–60 秒", note: "腰贴地，动作慢")
                ],
                cardio: cardio, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        default:
            return DailyPlan(
                id: "fatloss-C", title: "减脂 · 全身循环 C", focus: "腿 · 胸 · 背 · 核心",
                subtitle: subtitle,
                items: [
                    p("腿举", 3, 12, rest: "90–120 秒", note: "背臀贴垫，膝盖不内扣"),
                    p("上斜哑铃卧推", 3, 10, rest: "90–120 秒", note: "下放至上胸，全幅度"),
                    p("单臂哑铃划船", 3, 10, unit: "次/侧", rest: "90–120 秒", note: "肘贴身，不转体"),
                    p("器械推肩", 3, 12, rest: "60–90 秒", note: "背贴靠垫，不耸肩"),
                    p("平板支撑", 3, 45, unit: "秒", rest: "60 秒", note: "核心收紧，不塌腰")
                ],
                cardio: cardio, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        }
    }

    // MARK: 健康：每周 2–3 次轻量全身 + 快走

    private static func health(_ i: Int) -> DailyPlan {
        let evidence = ["acsm2026", "pelland2026", "singer2024", "held2026", "who2020"]
        let volume = "健康成人每周至少 2 天力量训练，每个肌群 2–3 组起步；适应 2–4 周后，把每个动作加到 3 组，并可按需要增加 1 个辅助动作，逐步接近每肌群每周 10 组。"
        let subtitle = "每周任选 2–3 天完成 A / B / C，其余日快走或休息；先从 2 组开始，适应后再加组。"
        let cardio = PlanCardioDose(exerciseName: "快走", durationText: "20 分钟 · 中等强度",
                                    note: "每周累计 150 分钟中等强度有氧；可从 10 分钟起，分次完成也算。")

        switch i {
        case 0:
            return DailyPlan(
                id: "health-A", title: "健康 · 全身 A", focus: "腿 · 胸 · 背 · 核心",
                subtitle: subtitle,
                items: [
                    p("徒手深蹲", 2, 10, rest: "60–90 秒", note: "慢蹲慢起，膝盖对脚尖"),
                    p("上斜俯卧撑", 2, 8, rest: "60–90 秒", note: "手撑高台，身体成直线"),
                    p("弹力带划船", 2, 12, rest: "60–90 秒", note: "夹背停 1 秒，不耸肩"),
                    p("臀桥", 2, 12, rest: "60–90 秒", note: "顶点夹臀 1 秒，不塌腰"),
                    p("鸟狗", 2, 10, unit: "次/侧", rest: "45–60 秒", note: "对侧手脚伸直，骨盆不晃")
                ],
                cardio: cardio, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        case 1:
            return DailyPlan(
                id: "health-B", title: "健康 · 全身 B", focus: "腿 · 胸 · 背 · 肩 · 核心",
                subtitle: subtitle,
                items: [
                    p("高脚杯深蹲", 2, 10, rest: "60–90 秒", note: "挺胸下蹲，全幅度"),
                    p("器械推胸", 2, 10, rest: "60–90 秒", note: "推起不锁肘，慢放"),
                    p("高位下拉", 2, 10, rest: "60–90 秒", note: "先沉肩，拉至锁骨"),
                    p("哑铃推肩", 2, 10, rest: "60–90 秒", note: "轻重量，腰不反弓"),
                    p("死虫", 2, 10, unit: "次/侧", rest: "45–60 秒", note: "腰贴地，对侧手脚慢放")
                ],
                cardio: cardio, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        default:
            return DailyPlan(
                id: "health-C", title: "健康 · 全身 C", focus: "腿 · 胸 · 背 · 核心",
                subtitle: subtitle,
                items: [
                    p("腿举", 2, 12, rest: "60–90 秒", note: "背臀贴垫，膝盖不内扣"),
                    p("弹力带推胸", 2, 12, rest: "60–90 秒", note: "推起不锁肘，慢回"),
                    p("坐姿绳索划船", 2, 12, rest: "60–90 秒", note: "挺胸沉肩，夹背停 1 秒"),
                    p("哑铃侧平举", 2, 12, rest: "45–60 秒", note: "抬至肩高，不耸肩"),
                    p("卷腹", 2, 12, rest: "45–60 秒", note: "收腹卷起，不抱头硬拉")
                ],
                cardio: cardio, evidenceIDs: evidence, volumeNote: volume, progressionNote: commonProgression
            )
        }
    }

    // MARK: 辅助

    private static func p(_ name: String, _ sets: Int, _ reps: Int, unit: String = "次",
                          rest: String, note: String) -> PlanExerciseDose {
        PlanExerciseDose(exerciseID: ExerciseLibrary.byName(name)?.id ?? "missing:\(name)",
                         sets: sets, reps: reps, unit: unit, rest: rest, note: note)
    }
}
