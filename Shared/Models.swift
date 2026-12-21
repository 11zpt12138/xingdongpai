import Foundation

// MARK: - 用户资料

struct UserProfile: Codable, Equatable {
    var gender: String = "男"
    var age: Int = 28
    var height: Double = 175
    var weight: Double = 72
    var goal: String = "增肌"
    var targetWeight: Double = 70
    /// 系统训练阶段：新手 / 进阶 / 高级（与 BMI 分级一起决定今日推荐计划）
    var trainingLevel: String = TrainingLevel.beginner.rawValue

    var bmi: Double {
        guard height > 0 else { return 0 }
        return weight / ((height / 100) * (height / 100))
    }

    /// 当前阶段（容错：旧存档或异常值回落到新手）
    var level: TrainingLevel {
        TrainingLevel(rawValue: trainingLevel) ?? .beginner
    }

    /// 当前 BMI 分级（中国成人标准）
    var bmiCategory: BMICategory {
        BMICategory(bmi: bmi)
    }

    /// 依据常见运动医学建议：男性必需脂肪 3-5%，健康 10-20%；女性必需 10-13%，健康 18-28%。
    var healthyBodyFatRange: ClosedRange<Double> {
        gender == "女" ? 18...28 : 10...20
    }

    var suggestedBodyFat: Double {
        gender == "女" ? 23 : 15
    }
}

// 旧存档（没有 trainingLevel 字段）保持兼容：缺失时回落到「新手」，不清空用户资料
extension UserProfile {
    private enum CodingKeys: String, CodingKey {
        case gender, age, height, weight, goal, targetWeight, trainingLevel
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        gender = try c.decodeIfPresent(String.self, forKey: .gender) ?? "男"
        age = try c.decodeIfPresent(Int.self, forKey: .age) ?? 28
        height = try c.decodeIfPresent(Double.self, forKey: .height) ?? 175
        weight = try c.decodeIfPresent(Double.self, forKey: .weight) ?? 72
        goal = try c.decodeIfPresent(String.self, forKey: .goal) ?? "增肌"
        targetWeight = try c.decodeIfPresent(Double.self, forKey: .targetWeight) ?? 70
        trainingLevel = try c.decodeIfPresent(String.self, forKey: .trainingLevel)
            ?? TrainingLevel.beginner.rawValue
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(gender, forKey: .gender)
        try c.encode(age, forKey: .age)
        try c.encode(height, forKey: .height)
        try c.encode(weight, forKey: .weight)
        try c.encode(goal, forKey: .goal)
        try c.encode(targetWeight, forKey: .targetWeight)
        try c.encode(trainingLevel, forKey: .trainingLevel)
    }
}

// MARK: - 动作库

struct Exercise: Identifiable, Hashable, Codable {
    let id: String
    /// 部位分类：胸 / 背 / 肩 / 臂 / 腿 / 臀 / 核心 / 有氧
    let group: String
    let name: String
    let target: String
    let equipment: String
    let met: Double
    let cue: String
    let breath: String
    let category: String
}

enum ExerciseLibrary {
    /// 完整动作库：基础 122 个 + 扩充 78 个 = 200 个（扩充部分见 ExpandedExercises.swift）
    static let all: [Exercise] = base + expanded

    private static let base: [Exercise] = [
        Exercise(id: "bench", group: "胸", name: "平板杠铃卧推", target: "胸大肌 · 肱三头肌 · 三角肌前束", equipment: "杠铃", met: 5.5,
                 cue: "肩胛后缩，肩胛下沉贴凳；杠落胸下缘，肘约 45°；双脚踩实地面，臀部不离凳；手腕中立，前臂垂直地面", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e001", group: "胸", name: "上斜杠铃卧推", target: "上胸 · 三角肌前束 · 肱三头肌", equipment: "杠铃", met: 5.5,
                 cue: "凳背 30–45°，肩胛贴紧；杠落上胸 / 锁骨下方；肘略收，前臂垂直地面；推起时胸肌发力，不耸肩", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e002", group: "胸", name: "下斜杠铃卧推", target: "下胸 · 肱三头肌", equipment: "杠铃", met: 5.5,
                 cue: "肩胛收紧贴凳，头不抬起；杠落胸下缘，肘微收；下放距离适中，不砸胸；推起呼气，不完全锁肘", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e003", group: "胸", name: "平板哑铃卧推", target: "胸大肌 · 肱三头肌", equipment: "哑铃", met: 5.5,
                 cue: "双手持铃，肩胛后缩贴凳；下放至哑铃与胸同高；肘约 45°，前臂垂直地面；推起时哑铃向中间靠拢", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e004", group: "胸", name: "上斜哑铃卧推", target: "上胸 · 三角肌前束 · 肱三头肌", equipment: "哑铃", met: 5.5,
                 cue: "凳背 30–45°，肩胛贴紧；哑铃下放至上胸 / 锁骨下方；肘略收，前臂垂直地面；推起时胸肌发力，不耸肩", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e005", group: "胸", name: "下斜哑铃卧推", target: "下胸 · 肱三头肌", equipment: "哑铃", met: 5.5,
                 cue: "肩胛收紧贴凳，头不抬起；哑铃下放至胸下缘，肘微收；下放距离适中，不砸胸；推起呼气，不完全锁肘", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e006", group: "胸", name: "哑铃飞鸟", target: "胸大肌", equipment: "哑铃", met: 5.5,
                 cue: "肘微屈约 15°，像抱一棵树；下放至胸肌有拉伸感；肘不低于肩，避免肩前侧受力；合拢时想“夹胸”而不是推", breath: "打开吸气，合拢呼气", category: "力量"),
        Exercise(id: "e007", group: "胸", name: "上斜哑铃飞鸟", target: "胸大肌", equipment: "哑铃", met: 5.5,
                 cue: "肘微屈约 15°，像抱一棵树；下放至胸肌有拉伸感；肘不低于肩，避免肩前侧受力；合拢时想“夹胸”而不是推", breath: "打开吸气，合拢呼气", category: "力量"),
        Exercise(id: "e008", group: "胸", name: "绳索夹胸", target: "胸大肌", equipment: "绳索", met: 5.5,
                 cue: "两脚前后站，身体略前倾；肘微屈固定，画弧合拢；合拢在胸前停 1 秒；还原时控制，别被绳索拉回", breath: "合拢呼气，还原吸气", category: "力量"),
        Exercise(id: "e009", group: "胸", name: "下斜绳索夹胸", target: "胸大肌", equipment: "绳索", met: 5.5,
                 cue: "两脚前后站，身体略前倾；肘微屈固定，画弧合拢；合拢在胸前停 1 秒；还原时控制，别被绳索拉回", breath: "合拢呼气，还原吸气", category: "力量"),
        Exercise(id: "e010", group: "胸", name: "蝴蝶机夹胸", target: "胸大肌", equipment: "器械", met: 5.5,
                 cue: "背部贴紧靠垫，肩膀下沉；前臂贴住挡板，不耸肩；合拢时胸肌发力停 1 秒；缓慢还原，不让配重砸回", breath: "合拢呼气，还原吸气", category: "力量"),
        Exercise(id: "e011", group: "胸", name: "器械推胸", target: "胸大肌 · 肱三头肌", equipment: "器械", met: 5.5,
                 cue: "座椅调到握把与胸同高；肩胛后缩贴稳靠垫；推起至手臂近伸直，不锁肘；下放至胸肌有拉伸感", breath: "推起呼气，下放吸气", category: "力量"),
        Exercise(id: "e012", group: "胸", name: "史密斯卧推", target: "胸大肌 · 肱三头肌", equipment: "器械", met: 5.5,
                 cue: "肩胛后缩贴凳，肩膀下沉；握距略宽于肩，肘约 45°；杠下放至触胸，轨迹固定；推起不锁肘，脚踩实地面", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e013", group: "胸", name: "双杠臂屈伸", target: "下胸 · 肱三头肌 · 三角肌前束", equipment: "自重", met: 5.5,
                 cue: "身体略前倾，肘微外展；下放至肩略低于肘即可；肩膀下沉，不要耸肩；推起时胸肌发力", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e014", group: "胸", name: "俯卧撑", target: "胸大肌 · 肱三头肌 · 核心", equipment: "自重", met: 5.5,
                 cue: "头-背-臀-踝一条直线；双手略宽于肩，肘约 45°；下放至胸口离地一拳；推到手臂伸直，不塌腰", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e015", group: "胸", name: "上斜俯卧撑", target: "胸大肌 · 肱三头肌 · 核心", equipment: "自重", met: 5.5,
                 cue: "手撑高台，身体成一直线；肘内收约 45°，不塌腰；下放至胸口接近台面；推起呼气，收紧核心", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e016", group: "胸", name: "下斜俯卧撑", target: "上胸 · 三角肌前束 · 肱三头肌", equipment: "自重", met: 5.5,
                 cue: "双脚垫高，核心收紧；头-背-臀-腿保持直线；下放至额头接近地面；肩胛前伸后缩，不耸肩", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e017", group: "胸", name: "哑铃仰卧上拉", target: "胸大肌 · 背阔肌 · 前锯肌", equipment: "哑铃", met: 5.5,
                 cue: "双手托住一只哑铃，肘微屈；手臂向头后下放，有拉伸即停；肋骨别外翻，腰贴实凳面；用胸背发力把哑铃拉回", breath: "下放吸气，拉回呼气", category: "力量"),
        Exercise(id: "e018", group: "胸", name: "地板卧推", target: "胸大肌 · 肱三头肌 · 三角肌前束", equipment: "杠铃", met: 5.5,
                 cue: "肩胛后缩，肩胛下沉贴凳；杠落胸下缘，肘约 45°；双脚踩实地面，臀部不离凳；手腕中立，前臂垂直地面", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e019", group: "背", name: "引体向上", target: "背阔肌 · 斜方肌中下束 · 肱二头肌", equipment: "自重", met: 5.5,
                 cue: "双手略宽于肩，先沉肩；拉至下巴过杠，胸口找杠；下放控制 2 秒，不完全松；不晃腿、不耸肩借力", breath: "拉起呼气，下放吸气", category: "力量"),
        Exercise(id: "e020", group: "背", name: "反握引体向上", target: "背阔肌 · 肱二头肌", equipment: "自重", met: 5.5,
                 cue: "掌心朝自己，略窄于肩；先沉肩，肘贴近身体拉；胸口找杠，下巴过杠；下放 2 秒，手臂接近伸直", breath: "拉起呼气，下放吸气", category: "力量"),
        Exercise(id: "e021", group: "背", name: "辅助引体向上", target: "背阔肌 · 肱二头肌", equipment: "器械", met: 5.5,
                 cue: "借助辅助垫或弹力带，别耸肩；先沉肩，再拉至下巴过杠；肘向下向后，胸口找杠；慢放 2 秒，保持身体稳定", breath: "拉起呼气，下放吸气", category: "力量"),
        Exercise(id: "pulldown", group: "背", name: "高位下拉", target: "背阔肌 · 大圆肌 · 菱形肌", equipment: "器械", met: 5.5,
                 cue: "握距宽于肩，身体略后倾；先沉肩，把杠拉到锁骨；肘向下向后，不靠手臂硬拉；慢慢放回，肩胛充分上提", breath: "下拉呼气，还原吸气", category: "力量"),
        Exercise(id: "e023", group: "背", name: "窄握高位下拉", target: "背阔肌 · 菱形肌", equipment: "器械", met: 5.5,
                 cue: "窄距对握，挺胸沉肩；肘贴近身体向下拉；拉至下胸位置，停 1 秒；控制放回，手臂接近伸直", breath: "下拉呼气，还原吸气", category: "力量"),
        Exercise(id: "e024", group: "背", name: "杠铃划船", target: "背阔肌 · 斜方肌中束 · 菱形肌", equipment: "杠铃", met: 5.5,
                 cue: "屈髋俯身约 45°，背挺直；杠贴身拉起，肘向后走；顶点夹紧肩胛停 1 秒；下放控制，不借腰起身", breath: "拉起呼气，下放吸气", category: "力量"),
        Exercise(id: "e025", group: "背", name: "俯身哑铃划船", target: "背阔肌 · 斜方肌中束 · 肱二头肌", equipment: "哑铃", met: 5.5,
                 cue: "一手撑凳，背部保持平直；向髋部拉起，肘贴近身体；顶点夹背 1 秒，不耸肩；下放拉长背阔肌，躯干不转", breath: "拉起呼气，下放吸气", category: "力量"),
        Exercise(id: "e026", group: "背", name: "单臂哑铃划船", target: "背阔肌 · 斜方肌中束 · 肱二头肌", equipment: "哑铃", met: 5.5,
                 cue: "一手撑凳，背部保持平直；向髋部拉起，肘贴近身体；顶点夹背 1 秒，不耸肩；下放拉长背阔肌，躯干不转", breath: "拉起呼气，下放吸气", category: "力量"),
        Exercise(id: "e027", group: "背", name: "T杠划船", target: "背阔肌 · 斜方肌中束 · 菱形肌", equipment: "杠铃", met: 5.5,
                 cue: "双脚夹住杠端，俯身挺胸；拉起时肘向后，杠贴近胸腹；顶点夹紧肩胛停 1 秒；下放控制，不借腰起身", breath: "拉起呼气，下放吸气", category: "力量"),
        Exercise(id: "row", group: "背", name: "坐姿绳索划船", target: "背阔肌 · 菱形肌 · 斜方肌中束", equipment: "绳索", met: 5.5,
                 cue: "双脚踩实踏板，膝盖微屈；挺胸沉肩，拉向肚脐；肘贴身体向后，夹紧肩胛；慢放回位，腰不反复弯", breath: "拉回呼气，前伸吸气", category: "力量"),
        Exercise(id: "e029", group: "背", name: "器械划船", target: "背阔肌 · 菱形肌 · 斜方肌中束", equipment: "器械", met: 5.5,
                 cue: "双脚踩实踏板，膝盖微屈；挺胸沉肩，拉向肚脐；肘贴身体向后，夹紧肩胛；慢放回位，腰不反复弯", breath: "拉回呼气，前伸吸气", category: "力量"),
        Exercise(id: "e030", group: "背", name: "单臂绳索划船", target: "背阔肌 · 斜方肌中束 · 肱二头肌", equipment: "绳索", met: 5.5,
                 cue: "一手撑凳，背部保持平直；向髋部拉起，肘贴近身体；顶点夹背 1 秒，不耸肩；下放拉长背阔肌，躯干不转", breath: "拉起呼气，下放吸气", category: "力量"),
        Exercise(id: "e031", group: "背", name: "反向划船", target: "背阔肌 · 核心 · 肱二头肌", equipment: "自重", met: 5.5,
                 cue: "身体绷直成一条线，脚跟撑地；拉至胸口接近杠，肘向后；核心收紧，不塌腰；下放控制到手臂伸直", breath: "拉起呼气，下放吸气", category: "力量"),
        Exercise(id: "deadlift", group: "背", name: "传统硬拉", target: "臀大肌 · 腘绳肌 · 竖脊肌 · 斜方肌", equipment: "杠铃", met: 6.0,
                 cue: "杠贴小腿，肩略在杠前；屈髋屈膝，背部保持中立；脚跟蹬地站起，杠贴腿走；顶点夹臀，不后仰", breath: "起杠前吸气绷紧核心，站起呼气", category: "力量"),
        Exercise(id: "e033", group: "背", name: "罗马尼亚硬拉", target: "腘绳肌 · 臀大肌 · 竖脊肌", equipment: "杠铃", met: 6.0,
                 cue: "膝微屈固定，不做成深蹲；屈髋把臀往后推；杠贴大腿下放至膝下；大腿后侧拉紧即起身", breath: "下放吸气，起身呼气", category: "力量"),
        Exercise(id: "e034", group: "背", name: "直腿硬拉", target: "腘绳肌 · 臀大肌 · 竖脊肌", equipment: "杠铃", met: 6.0,
                 cue: "膝几乎伸直，微屈不锁死；屈髋俯身，背保持平直；杠贴腿下放至小腿中段；大腿后侧拉紧就起身", breath: "下放吸气，起身呼气", category: "力量"),
        Exercise(id: "e035", group: "背", name: "直臂下压", target: "背阔肌 · 大圆肌 · 核心", equipment: "绳索", met: 5.5,
                 cue: "肘微屈固定，手臂接近伸直；背阔肌发力压向大腿；躯干稳定，不耸肩；还原时控制到头顶前方", breath: "下压呼气，还原吸气", category: "力量"),
        Exercise(id: "e036", group: "背", name: "山羊挺身", target: "竖脊肌 · 臀大肌 · 腘绳肌", equipment: "器械", met: 5.5,
                 cue: "髋部卡在垫上，双脚固定；屈髋下俯，背部保持平直；臀腿发力抬起到躯干成直线；不过度反弓，顶端不甩", breath: "下俯吸气，抬起呼气", category: "力量"),
        Exercise(id: "e037", group: "背", name: "杠铃耸肩", target: "斜方肌上束", equipment: "杠铃", met: 5.5,
                 cue: "双手持哑铃与肩同宽，手臂伸直；肩膀垂直向上耸，靠近耳朵；顶端停 1 秒，不转肩；慢放，不借身体起伏", breath: "上耸呼气，下放吸气", category: "力量"),
        Exercise(id: "e038", group: "背", name: "哑铃耸肩", target: "斜方肌上束", equipment: "哑铃", met: 5.5,
                 cue: "双手持哑铃与肩同宽，手臂伸直；肩膀垂直向上耸，靠近耳朵；顶端停 1 秒，不转肩；慢放，不借身体起伏", breath: "上耸呼气，下放吸气", category: "力量"),
        Exercise(id: "ohp", group: "肩", name: "站姿杠铃推举", target: "三角肌 · 肱三头肌 · 核心", equipment: "杠铃", met: 4.8,
                 cue: "核心收紧，肋骨不外翻；杠从锁骨推起，过头后头稍前送；手肘不锁死，下放至下巴；臀腿收紧，不后仰借力", breath: "推起呼气，下放吸气", category: "力量"),
        Exercise(id: "e040", group: "肩", name: "坐姿杠铃推举", target: "三角肌 · 肱三头肌 · 核心", equipment: "杠铃", met: 4.8,
                 cue: "核心收紧，肋骨不外翻；杠从锁骨推起，过头后头稍前送；手肘不锁死，下放至下巴；臀腿收紧，不后仰借力", breath: "推起呼气，下放吸气", category: "力量"),
        Exercise(id: "e041", group: "肩", name: "哑铃推肩", target: "三角肌 · 肱三头肌", equipment: "哑铃", met: 4.8,
                 cue: "掌心朝前，肘略在肩前；推起时哑铃在头顶上方靠拢；下放至耳侧，不耸肩；核心收紧，腰不反弓", breath: "推起呼气，下放吸气", category: "力量"),
        Exercise(id: "e042", group: "肩", name: "阿诺德推举", target: "三角肌前中束 · 肱三头肌", equipment: "哑铃", met: 4.8,
                 cue: "掌心朝自己起始，肘在胸前；推起时旋转至掌心朝前；肘不完全锁死，弧线上升；缓慢下放，核心收紧", breath: "推起呼气，下放吸气", category: "力量"),
        Exercise(id: "e043", group: "肩", name: "史密斯推肩", target: "三角肌 · 肱三头肌 · 核心", equipment: "器械", met: 4.8,
                 cue: "核心收紧，肋骨不外翻；杠从锁骨推起，过头后头稍前送；手肘不锁死，下放至下巴；臀腿收紧，不后仰借力", breath: "推起呼气，下放吸气", category: "力量"),
        Exercise(id: "e044", group: "肩", name: "哑铃侧平举", target: "三角肌中束", equipment: "哑铃", met: 4.8,
                 cue: "肘微屈，小臂略低于肩；向两侧抬至与肩同高；想象手肘向外顶，不耸肩；慢放 2 秒，不借惯性", breath: "抬起呼气，下放吸气", category: "力量"),
        Exercise(id: "e045", group: "肩", name: "绳索侧平举", target: "三角肌中束", equipment: "绳索", met: 4.8,
                 cue: "肘微屈，小臂略低于肩；向两侧抬至与肩同高；想象手肘向外顶，不耸肩；慢放 2 秒，不借惯性", breath: "抬起呼气，下放吸气", category: "力量"),
        Exercise(id: "e046", group: "肩", name: "器械侧平举", target: "三角肌中束", equipment: "器械", met: 4.8,
                 cue: "肘微屈，小臂略低于肩；向两侧抬至与肩同高；想象手肘向外顶，不耸肩；慢放 2 秒，不借惯性", breath: "抬起呼气，下放吸气", category: "力量"),
        Exercise(id: "e047", group: "肩", name: "哑铃前平举", target: "三角肌前束", equipment: "哑铃", met: 4.8,
                 cue: "掌心朝下，手臂微屈；抬至与肩同高即停；躯干稳定，不前后晃；控制下放，可左右交替", breath: "抬起呼气，下放吸气", category: "力量"),
        Exercise(id: "e048", group: "肩", name: "俯身哑铃飞鸟", target: "三角肌后束 · 菱形肌", equipment: "哑铃", met: 4.8,
                 cue: "俯身约 45°，背挺直；肘微屈，向两侧后打开；夹紧肩胛停 1 秒；不耸肩，慢放还原", breath: "打开呼气，还原吸气", category: "力量"),
        Exercise(id: "e049", group: "肩", name: "反向蝴蝶机", target: "三角肌后束 · 菱形肌", equipment: "器械", met: 4.8,
                 cue: "胸口贴住靠垫，肩下沉；肘微屈，向后打开至两侧；夹紧上背与后束；慢放，不让配重砸回", breath: "打开呼气，还原吸气", category: "力量"),
        Exercise(id: "e050", group: "肩", name: "杠铃直立划船", target: "三角肌中束 · 斜方肌", equipment: "杠铃", met: 4.8,
                 cue: "握距略窄于肩，杠贴身体；肘领先向上提至胸高；提到锁骨就停，不耸肩；慢放，不借惯性", breath: "上提呼气，下放吸气", category: "力量"),
        Exercise(id: "e051", group: "肩", name: "面拉", target: "三角肌后束 · 肩袖 · 斜方肌中束", equipment: "绳索", met: 4.8,
                 cue: "绳索调到额头高度；拉向面部两侧，肘高于手；手腕外旋，夹紧肩胛；慢放，不耸肩不后退", breath: "拉回呼气，还原吸气", category: "力量"),
        Exercise(id: "e052", group: "肩", name: "倒立撑", target: "三角肌 · 肱三头肌 · 核心", equipment: "自重", met: 4.8,
                 cue: "双手略宽于肩，核心收紧；身体成一直线，不塌腰；屈肘下放至头接近地面；推起时肩胛上回旋", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e053", group: "肩", name: "古巴推举", target: "三角肌后束 · 肩袖", equipment: "哑铃", met: 4.8,
                 cue: "俯身或坐姿，肘抬平；先前臂外旋，再向上推；动作慢，重量轻；核心稳定，不耸肩", breath: "外旋吸气，上推呼气", category: "力量"),
        Exercise(id: "e054", group: "臂", name: "杠铃弯举", target: "肱二头肌 · 肱肌", equipment: "杠铃", met: 4.0,
                 cue: "大臂贴紧身体，肘固定；弯举至前臂接近垂直；顶点挤压二头停 1 秒；慢放 2 秒，不晃身体", breath: "弯举呼气，下放吸气", category: "力量"),
        Exercise(id: "e055", group: "臂", name: "哑铃弯举", target: "肱二头肌 · 肱肌", equipment: "哑铃", met: 4.0,
                 cue: "大臂贴紧身体，肘固定；弯举至前臂接近垂直；顶点挤压二头停 1 秒；慢放 2 秒，不晃身体", breath: "弯举呼气，下放吸气", category: "力量"),
        Exercise(id: "e056", group: "臂", name: "锤式弯举", target: "肱肌 · 肱桡肌 · 肱二头肌", equipment: "哑铃", met: 4.0,
                 cue: "掌心相对，像握着锤子；肘固定，弯举至肩前；手腕中立，不内扣；慢放，不甩身体", breath: "弯举呼气，下放吸气", category: "力量"),
        Exercise(id: "e057", group: "臂", name: "牧师凳弯举", target: "肱二头肌 · 肱肌", equipment: "器械", met: 4.0,
                 cue: "大臂贴住斜垫，腋下顶紧；弯至前臂垂直即停，别抬肘；下放至接近伸直，不锁死；慢放 2 秒，不借肩", breath: "弯举呼气，下放吸气", category: "力量"),
        Exercise(id: "e058", group: "臂", name: "绳索弯举", target: "肱二头肌 · 肱肌", equipment: "绳索", met: 4.0,
                 cue: "大臂贴紧身体，肘固定；弯举至前臂接近垂直；顶点挤压二头停 1 秒；慢放 2 秒，不晃身体", breath: "弯举呼气，下放吸气", category: "力量"),
        Exercise(id: "e059", group: "臂", name: "集中弯举", target: "肱二头肌", equipment: "哑铃", met: 4.0,
                 cue: "坐姿，肘顶住同侧大腿内侧；只动前臂，顶点停 1 秒；手腕中立，不勾手；慢放，不借肩起身", breath: "弯举呼气，下放吸气", category: "力量"),
        Exercise(id: "e060", group: "臂", name: "斜托哑铃弯举", target: "肱二头肌 · 肱肌", equipment: "哑铃", met: 4.0,
                 cue: "大臂贴紧身体，肘固定；弯举至前臂接近垂直；顶点挤压二头停 1 秒；慢放 2 秒，不晃身体", breath: "弯举呼气，下放吸气", category: "力量"),
        Exercise(id: "e061", group: "臂", name: "反握弯举", target: "肱二头肌 · 肱肌", equipment: "杠铃", met: 4.0,
                 cue: "大臂贴紧身体，肘固定；弯举至前臂接近垂直；顶点挤压二头停 1 秒；慢放 2 秒，不晃身体", breath: "弯举呼气，下放吸气", category: "力量"),
        Exercise(id: "e062", group: "臂", name: "窄距卧推", target: "肱三头肌 · 胸大肌内侧", equipment: "杠铃", met: 4.0,
                 cue: "握距与肩同宽，肘贴身；杠落向胸下缘，肘不外展；三头肌发力推起；不锁肘，脚踩实地面", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e063", group: "臂", name: "绳索下压", target: "肱三头肌", equipment: "绳索", met: 4.0,
                 cue: "大臂贴身体，肘固定；压至手臂伸直，顶端停 1 秒；不耸肩、不前倾压体重；还原至前臂接近水平", breath: "下压呼气，还原吸气", category: "力量"),
        Exercise(id: "e064", group: "臂", name: "单臂绳索下压", target: "肱三头肌", equipment: "绳索", met: 4.0,
                 cue: "侧对器械，大臂贴身固定；单手下压至伸直，手腕中立；躯干稳定，不转身借力；慢放，肘不前后晃", breath: "下压呼气，还原吸气", category: "力量"),
        Exercise(id: "e065", group: "臂", name: "过顶哑铃臂屈伸", target: "肱三头肌长头", equipment: "哑铃", met: 4.0,
                 cue: "双手托一只哑铃，大臂靠近耳朵；屈肘下放至头后；肘尖朝上，不外展；三头发力伸直，肋骨别外翻", breath: "伸直呼气，下放吸气", category: "力量"),
        Exercise(id: "e066", group: "臂", name: "仰卧杠铃臂屈伸", target: "肱三头肌", equipment: "杠铃", met: 4.0,
                 cue: "仰卧，大臂垂直地面固定；屈肘把杠放到额头上方；只动前臂，肘不前后晃；伸直不锁肘，慢放", breath: "伸直呼气，下放吸气", category: "力量"),
        Exercise(id: "e067", group: "臂", name: "凳上反屈伸", target: "肱三头肌 · 三角肌前束", equipment: "自重", met: 4.0,
                 cue: "双手撑凳边，臀贴凳沿；屈肘下放至大臂与地面平行；肘向后，肩下沉不耸；推起伸直，臀不远离凳", breath: "下放吸气，推起呼气", category: "力量"),
        Exercise(id: "e068", group: "臂", name: "杠铃腕弯举", target: "前臂屈肌群", equipment: "杠铃", met: 3.0,
                 cue: "前臂贴住大腿或凳面；手腕向上卷到最高；幅度小而慢，不抬前臂；下放至有拉伸感", breath: "上卷呼气，下放吸气", category: "力量"),
        Exercise(id: "squat", group: "腿", name: "杠铃深蹲", target: "股四头肌 · 臀大肌 · 核心", equipment: "杠铃", met: 6.0,
                 cue: "双脚与肩同宽，脚尖微外展；吸气屈髋屈膝，背保持中立；膝盖对脚尖，蹲至大腿平行；脚跟发力站起，起身呼气", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "e070", group: "腿", name: "前蹲", target: "股四头肌 · 臀大肌 · 核心", equipment: "杠铃", met: 6.5,
                 cue: "杠架在锁骨前，肘抬高；躯干尽量直立下蹲；膝盖对脚尖，脚跟发力；蹲至大腿平行起身", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "e071", group: "腿", name: "高脚杯深蹲", target: "股四头肌 · 臀大肌 · 核心", equipment: "哑铃", met: 5.5,
                 cue: "双手托哑铃贴胸，肘向下；挺胸，屈髋屈膝下蹲；蹲至大腿与地面平行；脚跟发力站起", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "e072", group: "腿", name: "史密斯深蹲", target: "股四头肌 · 臀大肌", equipment: "器械", met: 6.0,
                 cue: "双脚略前放，背贴靠垫 / 轨迹；屈膝下蹲，膝盖对脚尖；蹲至大腿接近平行，不抬臀；脚跟发力站起，不锁膝", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "e073", group: "腿", name: "腿举", target: "股四头肌 · 臀大肌", equipment: "器械", met: 6.0,
                 cue: "背和臀贴紧靠垫，腰不悬空；双脚踩实踏板，与肩同宽；屈膝下放至约 90°；膝盖不内扣，推起不锁膝", breath: "下放吸气，蹬起呼气", category: "力量"),
        Exercise(id: "e074", group: "腿", name: "单腿腿举", target: "股四头肌 · 臀大肌", equipment: "器械", met: 5.5,
                 cue: "背和臀贴紧靠垫，腰不悬空；双脚踩实踏板，与肩同宽；屈膝下放至约 90°；膝盖不内扣，推起不锁膝", breath: "下放吸气，蹬起呼气", category: "力量"),
        Exercise(id: "e075", group: "腿", name: "哈克深蹲", target: "股四头肌 · 臀大肌", equipment: "器械", met: 6.0,
                 cue: "双脚略前放，背贴靠垫 / 轨迹；屈膝下蹲，膝盖对脚尖；蹲至大腿接近平行，不抬臀；脚跟发力站起，不锁膝", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "e076", group: "腿", name: "保加利亚分腿蹲", target: "股四头肌 · 臀大肌", equipment: "哑铃", met: 6.0,
                 cue: "前脚踩实，后脚脚背搭凳；躯干略前倾，核心收紧；下蹲至前腿大腿近水平；前脚跟发力站起，膝对脚尖", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "e077", group: "腿", name: "哑铃箭步蹲", target: "股四头肌 · 臀大肌", equipment: "哑铃", met: 5.5,
                 cue: "前脚踩实，后脚脚背搭凳；躯干略前倾，核心收紧；下蹲至前腿大腿近水平；前脚跟发力站起，膝对脚尖", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "e078", group: "腿", name: "反向箭步蹲", target: "股四头肌 · 臀大肌", equipment: "哑铃", met: 5.5,
                 cue: "前脚踩实，后脚脚背搭凳；躯干略前倾，核心收紧；下蹲至前腿大腿近水平；前脚跟发力站起，膝对脚尖", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "legext", group: "腿", name: "腿屈伸", target: "股四头肌", equipment: "器械", met: 5.5,
                 cue: "背贴靠垫，双手握把手；勾脚尖，小腿发力抬起；顶点停 1 秒，感受股四头；慢放，不完全放到底", breath: "抬起呼气，下放吸气", category: "力量"),
        Exercise(id: "e080", group: "腿", name: "俯卧腿弯举", target: "腘绳肌", equipment: "器械", met: 5.5,
                 cue: "俯卧，髋部贴紧垫子；脚踝勾住滚垫，脚跟向臀；顶峰停 1 秒，不抬臀；慢放，不完全伸直", breath: "弯起呼气，下放吸气", category: "力量"),
        Exercise(id: "e081", group: "腿", name: "坐姿腿弯举", target: "腘绳肌", equipment: "器械", met: 5.5,
                 cue: "俯卧，髋部贴紧垫子；脚踝勾住滚垫，脚跟向臀；顶峰停 1 秒，不抬臀；慢放，不完全伸直", breath: "弯起呼气，下放吸气", category: "力量"),
        Exercise(id: "e082", group: "腿", name: "站姿提踵", target: "腓肠肌 · 比目鱼肌", equipment: "器械", met: 4.5,
                 cue: "前脚掌踩实踏板，脚跟悬空；踮到最高停 1 秒；慢慢下放至小腿有拉伸；膝盖微屈不锁死，不弹震", breath: "踮起呼气，下放吸气", category: "力量"),
        Exercise(id: "e083", group: "腿", name: "坐姿提踵", target: "腓肠肌 · 比目鱼肌", equipment: "器械", met: 4.0,
                 cue: "前脚掌踩实踏板，脚跟悬空；踮到最高停 1 秒；慢慢下放至小腿有拉伸；膝盖微屈不锁死，不弹震", breath: "踮起呼气，下放吸气", category: "力量"),
        Exercise(id: "e084", group: "腿", name: "徒手深蹲", target: "股四头肌 · 臀大肌", equipment: "自重", met: 5.5,
                 cue: "双脚与肩同宽，脚尖微外展；手臂前伸保持平衡；屈髋屈膝，背挺直；膝盖对脚尖，脚跟发力", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "e085", group: "腿", name: "手枪深蹲", target: "股四头肌 · 臀大肌 · 核心", equipment: "自重", met: 5.5,
                 cue: "单脚站立，另一条腿前伸；屈髋下蹲，支撑膝对脚尖；核心收紧，控制到最低；脚跟发力慢慢站起", breath: "下蹲吸气，起身呼气", category: "力量"),
        Exercise(id: "e086", group: "腿", name: "深蹲跳", target: "股四头肌 · 臀大肌 · 小腿", equipment: "自重", met: 8.0,
                 cue: "下蹲蓄力，双臂后摆；爆发跳起，身体伸展；落地屈膝缓冲，膝盖对脚尖；落地稳住再下一次", breath: "起跳呼气，落地吸气", category: "力量"),
        Exercise(id: "e087", group: "腿", name: "跳箱", target: "股四头肌 · 臀大肌 · 小腿", equipment: "自重", met: 8.0,
                 cue: "双脚起跳，双臂带起；轻落箱面，屈膝缓冲；站直后再下箱，不跳下；膝盖对脚尖，不内扣", breath: "起跳呼气，落地吸气", category: "力量"),
        Exercise(id: "e088", group: "臀", name: "杠铃臀推", target: "臀大肌 · 腘绳肌", equipment: "杠铃", met: 6.0,
                 cue: "肩胛下缘靠凳，双脚踩实；臀发力顶起至躯干成直线；顶点夹臀停 1 秒，不塌腰；慢放，肋骨不外翻", breath: "顶起呼气，下放吸气", category: "力量"),
        Exercise(id: "e089", group: "臀", name: "臀桥", target: "臀大肌 · 腘绳肌", equipment: "自重", met: 4.5,
                 cue: "仰卧屈膝，脚跟离臀一拳；臀发力顶起，肩-髋-膝成线；顶点夹臀停 1 秒；慢放，腰不先发力", breath: "顶起呼气，下放吸气", category: "力量"),
        Exercise(id: "e090", group: "臀", name: "单腿臀桥", target: "臀大肌 · 腘绳肌", equipment: "自重", met: 5.0,
                 cue: "仰卧屈膝，脚跟离臀一拳；臀发力顶起，肩-髋-膝成线；顶点夹臀停 1 秒；慢放，腰不先发力", breath: "顶起呼气，下放吸气", category: "力量"),
        Exercise(id: "e091", group: "臀", name: "髋外展", target: "臀中肌 · 臀小肌", equipment: "器械", met: 5.0,
                 cue: "骨盆保持稳定，不前后翻；臀中肌发力向侧上方抬；脚尖朝前，不借腰甩腿；慢放，全程控制", breath: "抬起呼气，下放吸气", category: "力量"),
        Exercise(id: "e092", group: "臀", name: "绳索后踢腿", target: "臀大肌", equipment: "绳索", met: 4.5,
                 cue: "身体略前倾，核心收紧；腿向后上方踢，臀发力；不塌腰、不甩腿；顶点停 1 秒，慢放", breath: "后踢呼气，还原吸气", category: "力量"),
        Exercise(id: "e093", group: "臀", name: "相扑硬拉", target: "臀大肌 · 大腿内收肌 · 竖脊肌", equipment: "杠铃", met: 6.5,
                 cue: "双脚宽于肩，脚尖外展约 30°；杠贴小腿，屈髋下蹲握杠；脚跟发力站起，膝对脚尖；顶点夹臀，不弓背不后仰", breath: "起杠前吸气绷紧核心，站起呼气", category: "力量"),
        Exercise(id: "e094", group: "臀", name: "侧卧抬腿", target: "臀中肌 · 臀小肌", equipment: "自重", met: 5.0,
                 cue: "骨盆保持稳定，不前后翻；臀中肌发力向侧上方抬；脚尖朝前，不借腰甩腿；慢放，全程控制", breath: "抬起呼气，下放吸气", category: "力量"),
        Exercise(id: "e095", group: "臀", name: "弹力带侧步", target: "臀中肌 · 臀小肌", equipment: "弹力带", met: 5.0,
                 cue: "骨盆保持稳定，不前后翻；臀中肌发力向侧上方抬；脚尖朝前，不借腰甩腿；慢放，全程控制", breath: "抬起呼气，下放吸气", category: "力量"),
        Exercise(id: "e096", group: "核心", name: "卷腹", target: "腹直肌 · 核心", equipment: "自重", met: 4.0,
                 cue: "下背贴地 / 固定，不借腰；收腹卷起肩胛离地；下巴微收，不抱头硬拉；顶点呼气停 1 秒，慢放", breath: "卷起呼气，下放吸气", category: "核心"),
        Exercise(id: "e097", group: "核心", name: "仰卧起坐", target: "腹直肌 · 核心", equipment: "自重", met: 4.0,
                 cue: "下背贴地 / 固定，不借腰；收腹卷起肩胛离地；下巴微收，不抱头硬拉；顶点呼气停 1 秒，慢放", breath: "卷起呼气，下放吸气", category: "核心"),
        Exercise(id: "e098", group: "核心", name: "悬垂举腿", target: "下腹 · 髂腰肌 · 前臂", equipment: "自重", met: 5.0,
                 cue: "双手握杠，先沉肩收核心；骨盆后倾，腿 / 膝抬向胸口；不晃身体，不借惯性；控制下放，保持张力", breath: "抬腿呼气，下放吸气", category: "核心"),
        Exercise(id: "e099", group: "核心", name: "悬垂屈膝举腿", target: "下腹 · 髂腰肌 · 前臂", equipment: "自重", met: 4.5,
                 cue: "双手握杠，先沉肩收核心；骨盆后倾，腿 / 膝抬向胸口；不晃身体，不借惯性；控制下放，保持张力", breath: "抬腿呼气，下放吸气", category: "核心"),
        Exercise(id: "e100", group: "核心", name: "仰卧举腿", target: "下腹 · 髂腰肌", equipment: "自重", met: 4.0,
                 cue: "下背贴地，双手压住地面；双腿抬至垂直于地面；不甩腿，慢慢下放；下放至接近地面不触地", breath: "抬腿呼气，下放吸气", category: "核心"),
        Exercise(id: "e101", group: "核心", name: "俄罗斯转体", target: "腹斜肌 · 腹直肌", equipment: "负重", met: 4.0,
                 cue: "坐姿屈膝，躯干后倾约 45°；转动胸椎，重物移到体侧；核心收紧，不弓背；眼睛跟随手，动作慢", breath: "转体呼气，回正吸气", category: "核心"),
        Exercise(id: "plank", group: "核心", name: "平板支撑", target: "腹横肌 · 核心", equipment: "自重", met: 3.8,
                 cue: "肘在肩正下方，前臂贴地；头-背-臀-踝一条直线；收腹夹臀，不塌腰不撅臀；均匀呼吸，不憋气", breath: "保持均匀呼吸，不憋气", category: "核心"),
        Exercise(id: "e103", group: "核心", name: "侧平板支撑", target: "腹斜肌 · 臀中肌 · 肩袖", equipment: "自重", met: 3.5,
                 cue: "肘在肩正下方，双脚叠放；髋部抬高，身体成一条线；不塌腰，肩不耸；均匀呼吸，保持", breath: "保持均匀呼吸，不憋气", category: "核心"),
        Exercise(id: "e104", group: "核心", name: "健腹轮", target: "腹直肌 · 核心 · 背阔肌", equipment: "器械", met: 5.0,
                 cue: "跪姿握轮，核心收紧；缓慢向前推出，腰不塌；腹部发力拉回，不靠手臂；幅度由小到大，别贪远", breath: "推出吸气，拉回呼气", category: "核心"),
        Exercise(id: "e105", group: "核心", name: "绳索卷腹", target: "腹直肌 · 核心", equipment: "绳索", met: 4.0,
                 cue: "下背贴地 / 固定，不借腰；收腹卷起肩胛离地；下巴微收，不抱头硬拉；顶点呼气停 1 秒，慢放", breath: "卷起呼气，下放吸气", category: "核心"),
        Exercise(id: "e106", group: "核心", name: "死虫", target: "腹横肌 · 核心", equipment: "自重", met: 4.0,
                 cue: "仰卧，手臂伸直朝上；对侧手脚缓慢下放；腰始终贴地，呼气还原；换边，动作慢", breath: "下放吸气，还原呼气", category: "核心"),
        Exercise(id: "e107", group: "核心", name: "鸟狗", target: "核心 · 竖脊肌 · 臀大肌", equipment: "自重", met: 4.0,
                 cue: "四点跪姿，手在肩下膝在髋下；对侧手脚伸直，躯干不晃；收紧核心，不塌腰；慢放还原，换边", breath: "伸展呼气，还原吸气", category: "核心"),
        Exercise(id: "e108", group: "核心", name: "登山跑", target: "核心 · 髋屈肌 · 肩", equipment: "自重", met: 4.0,
                 cue: "双手撑地，肩在手腕上方；交替提膝向胸口；臀部不抬高，核心收紧；呼吸匀称，节奏稳", breath: "提膝呼气，还原吸气", category: "核心"),
        Exercise(id: "e109", group: "核心", name: "哑铃侧屈", target: "腹斜肌 · 腰方肌", equipment: "哑铃", met: 4.0,
                 cue: "站姿，一手持铃，一手抱头；身体向持铃侧屈，不前后倾；侧腹发力还原，动作慢；幅度适中，不甩腰", breath: "侧屈吸气，还原呼气", category: "核心"),
        Exercise(id: "run", group: "有氧", name: "跑步机慢跑", target: "心肺 · 下肢 · 核心", equipment: "器械", met: 9.0,
                 cue: "身体直立略前倾，目视前方；手臂屈肘 90° 前后摆；中前脚掌落地，步幅别过大；呼吸均匀，不扶扶手", breath: "鼻吸口呼，保持能说短句的强度", category: "有氧"),
        Exercise(id: "climb", group: "有氧", name: "跑步机爬坡", target: "心肺 · 臀腿后链", equipment: "器械", met: 7.0,
                 cue: "身体略前倾，不扶扶手；小步快频，全脚掌踩实；臀腿发力推地，核心收紧；目视前方，不低头看脚", breath: "鼻吸口呼，保持能说短句的强度", category: "有氧"),
        Exercise(id: "e112", group: "有氧", name: "椭圆机", target: "心肺 · 上下肢", equipment: "器械", met: 7.0,
                 cue: "双脚踩实踏板，膝盖微屈；手脚协调推拉，躯干直立；不塌腰，膝盖不内扣；匀速，不用惯性甩", breath: "均匀呼吸，不憋气", category: "有氧"),
        Exercise(id: "rower", group: "有氧", name: "划船机", target: "心肺 · 背 · 腿", equipment: "器械", met: 7.0,
                 cue: "发力顺序：腿→身体后倾→手臂；回桨顺序：手臂→身体→腿；背部挺直，不弓腰；腿蹬直后身体才后倒", breath: "拉桨呼气，回桨吸气", category: "有氧"),
        Exercise(id: "bike", group: "有氧", name: "动感单车", target: "心肺 · 股四头肌 · 臀", equipment: "器械", met: 8.0,
                 cue: "座椅与髋同高，脚踏最低膝微屈；躯干前倾，肘微屈握把；踩踏画圆，膝盖对脚尖；核心收紧，不左右晃", breath: "均匀呼吸，配合踏频", category: "有氧"),
        Exercise(id: "e115", group: "有氧", name: "爬楼机", target: "心肺 · 臀腿", equipment: "器械", met: 8.5,
                 cue: "身体直立，目视前方；全脚掌踩踏板，不踮脚；核心收紧，不扶扶手；匀速，膝盖对脚尖", breath: "均匀呼吸，不憋气", category: "有氧"),
        Exercise(id: "e116", group: "有氧", name: "跳绳", target: "心肺 · 小腿 · 肩", equipment: "自重", met: 10.0,
                 cue: "手腕摇绳，大臂贴近身体；前脚掌轻跳，膝微屈缓冲；落地安静，不后踢腿；呼吸均匀，节奏稳", breath: "均匀呼吸，不憋气", category: "有氧"),
        Exercise(id: "e117", group: "有氧", name: "开合跳", target: "心肺 · 全身", equipment: "自重", met: 8.0,
                 cue: "双脚开合与肩同宽，膝微屈；手臂头顶击掌，落地轻；核心收紧，不弯腰；节奏均匀，量力而行", breath: "均匀呼吸，不憋气", category: "有氧"),
        Exercise(id: "e118", group: "有氧", name: "波比跳", target: "心肺 · 全身", equipment: "自重", met: 10.0,
                 cue: "下蹲撑地→后跳成平板；收腿站起→向上跳起；平板时核心收紧不塌腰；落地屈膝缓冲", breath: "均匀呼吸，按自己的节奏", category: "有氧"),
        Exercise(id: "e119", group: "有氧", name: "高抬腿", target: "心肺 · 髋屈肌 · 核心", equipment: "自重", met: 8.0,
                 cue: "身体直立，手臂自然摆动；提膝至髋高，前脚掌落地；核心收紧，不后仰；节奏快而稳", breath: "均匀呼吸，不憋气", category: "有氧"),
        Exercise(id: "e120", group: "有氧", name: "战绳", target: "心肺 · 肩 · 核心", equipment: "器械", met: 8.0,
                 cue: "半蹲站稳，核心收紧；双臂交替快速上下甩绳；用肩和手臂发力，别弯腰；膝盖微屈，重心放低", breath: "短促有力呼吸，不憋气", category: "有氧"),
        Exercise(id: "e121", group: "有氧", name: "游泳", target: "心肺 · 全身", equipment: "自重", met: 8.0,
                 cue: "身体平直，头部稳定；手臂划水后段加速推水；打腿从髋部发力，幅度小；水中呼气，转头吸气", breath: "水中均匀呼气，转头吸气", category: "有氧"),
    ]

    /// 训练页与计划选择页的部位筛选顺序
    static let bodyParts: [String] = ["全部", "胸", "背", "肩", "臂", "腿", "臀", "核心", "有氧"]

    static func byID(_ id: String) -> Exercise? { all.first { $0.id == id } }

    static func byName(_ name: String) -> Exercise? { all.first { $0.name == name } }

    static func inGroup(_ group: String) -> [Exercise] {
        group == "全部" ? all : all.filter { $0.group == group }
    }

    static func recommended(for profile: UserProfile) -> [Exercise] {
        EvidencePlanner.today(for: profile).items.compactMap { Self.byID($0.exerciseID) }
    }
}

// MARK: - 训练记录

struct WorkoutSet: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var exerciseID: String
    var reps: Int
    var weight: Double
    var kcal: Double
    var date: Date = Date()
}

struct CardioRecord: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var kind: String
    var seconds: Int
    var distanceKM: Double
    var kcal: Double
    var avgHR: Int
    var date: Date = Date()
}

struct ActiveSession: Codable, Equatable {
    var mode: String = "strength"
    var exerciseID: String?
    var cardioKind: String?
    var startedAt: Date = Date()
    /// 暂停开始的时刻；nil 表示未暂停
    var pausedAt: Date? = nil
    /// 之前累计的暂停秒数（用于扣减训练时长）
    var pausedTotal: Double? = nil
    var elapsed: TimeInterval = 0
    var setsDone: Int = 0
    var distanceKM: Double = 0
    var kcal: Double = 0
    var avgHR: Int = 0
    var lastHapticAt: Date?
}

extension ActiveSession {
    /// 当前是否暂停中（手机与手表共用同一份快照）
    var isPaused: Bool { pausedAt != nil }

    /// 实际训练秒数：扣除暂停时间；暂停期间冻结在暂停时刻
    func activeSeconds(at now: Date = Date()) -> TimeInterval {
        let end = pausedAt ?? now
        return max(0, end.timeIntervalSince(startedAt) - (pausedTotal ?? 0))
    }

    var elapsedNow: TimeInterval { activeSeconds() }
}

// MARK: - 自定义每周训练计划

/// 计划里某个动作：沿用动作库 id，另存组数与次数
struct PlanItem: Codable, Equatable, Hashable {
    var exerciseID: String
    var sets: Int
    var reps: Int
}

/// 某一天的训练（title 选填，items 为空表示休息日）
struct PlanDay: Codable, Equatable {
    var title: String = ""
    var items: [PlanItem] = []
}

/// 用户自排的每周计划。days 下标 0=周一 … 6=周日（与原型一致）
struct MyPlan: Codable, Equatable {
    var on: Bool = false
    var days: [PlanDay] = Array(repeating: PlanDay(), count: 7)
}

/// 两端互传的完整快照。updatedAt 用于防止回环覆盖。
struct SyncPayload: Codable {
    var profile: UserProfile
    var sets: [WorkoutSet]
    var cardio: [CardioRecord]
    var active: ActiveSession?
    var isPro: Bool = false
    /// 吸气震动开关（手机与手表共用；旧存档没有该字段时按「开」处理）
    var hapticOn: Bool? = nil
    /// 自定义每周计划（旧存档没有该字段时按「未启用」处理）
    var myPlan: MyPlan? = nil
    /// 专业版试用开始时间（两端共用同一个起点）
    var trialStart: Date? = nil
    /// 当前版本的试用天数（TestFlight 30 天 / App Store 正式版 2 天），两端保持一致
    var trialDays: Int? = nil
    var updatedAt: Date = Date()
}

// MARK: - 有氧估算

/// 有氧训练实时估算：用动作 MET 与常见速度计算热量与距离（仅作训练参考）
enum CardioEstimator {
    static func met(_ kind: String) -> Double {
        switch kind {
        case "跑步": return 9.0
        case "爬坡走": return 7.0
        case "单车": return 8.0
        case "划船机": return 7.0
        default: return 7.0
        }
    }

    /// 估算时速（km/h）
    static func speedKMH(_ kind: String) -> Double {
        switch kind {
        case "跑步": return 8.0
        case "爬坡走": return 5.0
        case "单车": return 18.0
        case "划船机": return 9.0
        default: return 6.0
        }
    }

    static func metrics(kind: String, seconds: TimeInterval, weightKG: Double) -> (distanceKM: Double, kcal: Double) {
        let minutes = max(0, seconds) / 60.0
        let kcal = met(kind) * max(weightKG, 1) * 0.0175 * minutes
        let distance = speedKMH(kind) * max(0, seconds) / 3600.0
        return (distance, kcal)
    }
}

extension MyPlan {
    /// 周一=0。把 Date 换算成原型里的 0–6 下标
    static func dayIndex(for date: Date = Date()) -> Int {
        let w = Calendar.current.component(.weekday, from: date) // 周日=1
        return (w + 5) % 7
    }

    var hasAnyTraining: Bool { days.contains { !$0.items.isEmpty } }

    func todayItems(_ date: Date = Date()) -> [PlanItem] {
        guard on else { return [] }
        let i = Self.dayIndex(for: date)
        guard days.indices.contains(i) else { return [] }
        return days[i].items
    }

    func todayTitle(_ date: Date = Date()) -> String {
        let i = Self.dayIndex(for: date)
        guard days.indices.contains(i) else { return "" }
        let t = days[i].title.trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? "我的计划 · 今天" : t
    }
}

/// 热门分化模板：一键生成一周计划，用户仍可在「我的每周计划」里逐天修改。
/// 模板的容量与频率按 ACSM 2026（每肌群每周 ≥10 组、力量每肌群 ≥2 次）与 Pelland 2026（周容量优先、频率对肌肥大影响小）设计。
enum PlanTemplate: String, CaseIterable, Identifiable {
    case ppl3
    case ppl6
    case chestBackLegs
    case upperLower
    case fullBody

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ppl3: return "推 / 拉 / 腿 · 每周 3 练"
        case .ppl6: return "推 / 拉 / 腿 · 每周 6 练"
        case .chestBackLegs: return "胸 / 背 / 腿 · 三分化"
        case .upperLower: return "上 / 下肢 · 每周 4 练"
        case .fullBody: return "全身 A / B / C · 新手"
        }
    }

    var subtitle: String {
        switch self {
        case .ppl3: return "周一推、周三拉、周五腿；每肌群 1 次/周，单次容量更集中"
        case .ppl6: return "推、拉、腿各两轮 A/B 变式，每肌群 2 次/周，容量更均匀"
        case .chestBackLegs: return "周一胸、周三背、周五腿；经典三分化，每肌群 1 次/周"
        case .upperLower: return "周一/四上肢、周二/五下肢，每肌群 2 次/周"
        case .fullBody: return "每周 3 次全身，每肌群 2–3 次/周，动作少、易恢复"
        }
    }

    var badge: String {
        switch self {
        case .ppl3: return "省时"
        case .ppl6: return "进阶"
        case .chestBackLegs: return "经典"
        case .upperLower: return "均衡"
        case .fullBody: return "新手"
        }
    }

    /// 每个肌群每周被直接训练的次数（模板设计值）
    var frequencyTag: String {
        switch self {
        case .ppl3, .chestBackLegs: return "1 次/周"
        case .ppl6, .upperLower: return "2 次/周"
        case .fullBody: return "2–3 次/周"
        }
    }

    /// 模板对应的循证要点，套用后展示，避免用户只看到动作名而不知道依据
    var evidenceLine: String {
        switch self {
        case .ppl3:
            return "每肌群 1 次/周、单次约 23–24 组：适合每周只能练 3 天的人。增肌看周总容量；想提升力量，优先换成每肌群 2 次的模板。"
        case .ppl6:
            return "A/B 变式把每肌群周容量分到 2 次：多数肌群约 12–20 组/周，进阶者背部可到 20 组出头；复合动作全幅度，组间 90–180 秒。"
        case .chestBackLegs:
            return "每肌群 1 次/周、单次约 22–23 组；单次容量较集中、恢复时间更长。力量目标建议每肌群 ≥2 次。"
        case .upperLower:
            return "每肌群 2 次/周，多数肌群约 10–18 组/周；上下肢分开，力量与增肌兼顾，最贴近 ACSM 2026 的推荐。"
        case .fullBody:
            return "每周 3 次全身，每肌群 2–3 次/周；每个动作 3 组起步，2 周后把主项加到 4 组，逐步达到每肌群每周 ≥10 组。"
        }
    }

    func makeDays() -> [PlanDay] {
        var days = Array(repeating: PlanDay(), count: 7)
        switch self {
        case .ppl3:
            days[0] = Self.day("推 · 胸 / 肩 / 三头", [
                ("平板杠铃卧推", 4, 8), ("上斜哑铃卧推", 4, 10), ("蝴蝶机夹胸", 3, 12),
                ("坐姿哑铃推肩", 4, 8), ("哑铃侧平举", 4, 12), ("绳索下压", 4, 12)
            ])
            days[2] = Self.day("拉 · 背 / 后束 / 二头", [
                ("引体向上", 4, 8), ("高位下拉", 4, 10), ("杠铃划船", 4, 8),
                ("胸托哑铃划船", 3, 12), ("面拉", 4, 15), ("哑铃弯举", 4, 12)
            ])
            days[4] = Self.day("腿 · 股四头 / 腘绳 / 臀", [
                ("杠铃深蹲", 4, 8), ("罗马尼亚硬拉", 4, 10), ("腿举", 4, 12),
                ("坐姿腿弯举", 4, 12), ("杠铃臀推", 4, 10), ("站姿提踵", 4, 15)
            ])
        case .ppl6:
            days[0] = Self.day("推 A · 胸 / 肩 / 三头", [
                ("平板杠铃卧推", 4, 8), ("上斜哑铃卧推", 3, 10), ("坐姿哑铃推肩", 3, 8),
                ("哑铃侧平举", 3, 12), ("绳索下压", 3, 12)
            ])
            days[1] = Self.day("拉 A · 背 / 二头", [
                ("引体向上", 4, 8), ("杠铃划船", 4, 8), ("坐姿绳索划船", 3, 10),
                ("面拉", 3, 15), ("哑铃弯举", 3, 12)
            ])
            days[2] = Self.day("腿 A · 股四头 / 腘绳", [
                ("杠铃深蹲", 4, 8), ("罗马尼亚硬拉", 4, 8), ("腿举", 3, 12),
                ("坐姿腿弯举", 3, 12), ("站姿提踵", 4, 15)
            ])
            days[3] = Self.day("推 B · 上胸 / 肩 / 三头", [
                ("上斜杠铃卧推", 4, 8), ("器械推胸", 3, 10), ("器械推肩", 3, 10),
                ("单臂绳索侧平举", 3, 12), ("过顶绳索臂屈伸", 3, 12), ("蝴蝶机夹胸", 2, 15)
            ])
            days[4] = Self.day("拉 B · 背阔 / 后束 / 二头", [
                ("高位下拉", 4, 10), ("单臂哑铃划船", 3, 10), ("胸托T杠划船", 3, 12),
                ("反向蝴蝶机", 3, 15), ("锤式弯举", 3, 12), ("直臂下压", 2, 15)
            ])
            days[5] = Self.day("腿 B · 臀腿 / 小腿", [
                ("哈克深蹲", 4, 10), ("保加利亚分腿蹲", 3, 10), ("俯卧腿弯举", 3, 12),
                ("腿屈伸", 3, 15), ("杠铃臀推", 3, 10), ("坐姿提踵", 3, 15)
            ])
        case .chestBackLegs:
            days[0] = Self.day("胸日 · 胸 / 三头", [
                ("平板杠铃卧推", 4, 8), ("上斜杠铃卧推", 4, 10), ("器械推胸", 3, 10),
                ("哑铃飞鸟", 4, 12), ("双杠臂屈伸", 3, 10), ("绳索下压", 4, 12)
            ])
            days[2] = Self.day("背日 · 背 / 二头", [
                ("引体向上", 4, 8), ("杠铃划船", 4, 8), ("高位下拉", 4, 10),
                ("胸托T杠划船", 3, 12), ("直臂下压", 3, 15), ("哑铃弯举", 4, 12)
            ])
            days[4] = Self.day("腿日 · 腿 / 臀 / 小腿", [
                ("杠铃深蹲", 4, 8), ("罗马尼亚硬拉", 4, 10), ("腿举", 4, 12),
                ("坐姿腿弯举", 4, 12), ("杠铃臀推", 3, 10), ("站姿提踵", 4, 15)
            ])
        case .upperLower:
            days[0] = Self.day("上肢 A · 胸 / 背 / 肩", [
                ("平板杠铃卧推", 4, 8), ("杠铃划船", 4, 8), ("坐姿哑铃推肩", 3, 10),
                ("高位下拉", 3, 10), ("哑铃侧平举", 3, 12), ("绳索下压", 3, 12),
                ("哑铃弯举", 3, 12)
            ])
            days[1] = Self.day("下肢 A · 股四头 / 腘绳 / 核心", [
                ("杠铃深蹲", 4, 8), ("罗马尼亚硬拉", 4, 10), ("腿举", 3, 12),
                ("坐姿腿弯举", 3, 12), ("站姿提踵", 4, 15), ("健腹轮", 3, 10)
            ])
            days[3] = Self.day("上肢 B · 上胸 / 背 / 肩", [
                ("上斜哑铃卧推", 4, 10), ("单臂哑铃划船", 4, 10), ("器械推肩", 3, 10),
                ("胸托T杠划船", 3, 12), ("面拉", 3, 15), ("过顶绳索臂屈伸", 3, 12),
                ("锤式弯举", 3, 12)
            ])
            days[4] = Self.day("下肢 B · 臀腿 / 核心", [
                ("哈克深蹲", 4, 10), ("保加利亚分腿蹲", 3, 10), ("杠铃臀推", 4, 10),
                ("俯卧腿弯举", 3, 12), ("腿屈伸", 3, 15), ("坐姿提踵", 3, 15),
                ("悬垂举腿", 3, 10)
            ])
        case .fullBody:
            days[0] = Self.day("全身 A · 腿 / 胸 / 背", [
                ("杠铃深蹲", 3, 8), ("平板杠铃卧推", 3, 8), ("坐姿绳索划船", 3, 10),
                ("哑铃推肩", 3, 10), ("绳索下压", 3, 12), ("卷腹", 3, 15)
            ])
            days[2] = Self.day("全身 B · 腿 / 背 / 胸 / 核心", [
                ("罗马尼亚硬拉", 3, 10), ("高位下拉", 3, 10), ("上斜哑铃卧推", 3, 10),
                ("腿举", 3, 12), ("哑铃弯举", 3, 12), ("死虫", 3, 12)
            ])
            days[4] = Self.day("全身 C · 腿 / 臀 / 肩 / 背", [
                ("高脚杯深蹲", 3, 12), ("器械推胸", 3, 10), ("单臂哑铃划船", 3, 10),
                ("哑铃侧平举", 3, 12), ("杠铃臀推", 3, 10), ("悬垂举腿", 3, 10)
            ])
        }
        return days
    }

    private static func day(_ title: String, _ rows: [(String, Int, Int)]) -> PlanDay {
        let items = rows.compactMap { name, sets, reps -> PlanItem? in
            guard let ex = ExerciseLibrary.byName(name) else { return nil }
            return PlanItem(exerciseID: ex.id, sets: sets, reps: reps)
        }
        return PlanDay(title: title, items: items)
    }
}

let MYPLAN_DOW = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

extension Exercise {
    /// 动作要点列表：把 cue 按标点拆成短句，再补上呼吸节奏（对应原型 guideFor 的多条 cues）
    var cueList: [String] {
        var out = cue
            .split(whereSeparator: { "，,；;。".contains($0) })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if !breath.isEmpty { out.append("呼吸：" + breath) }
        return out
    }
}

// MARK: - 统计

enum Stats {
    static func kcalToday(_ sets: [WorkoutSet], _ cardio: [CardioRecord]) -> Double {
        let cal = Calendar.current
        let today = sets.filter { cal.isDateInToday($0.date) }.reduce(0) { $0 + $1.kcal }
        let run = cardio.filter { cal.isDateInToday($0.date) }.reduce(0) { $0 + $1.kcal }
        return today + run
    }

    static func kcalWeek(_ sets: [WorkoutSet], _ cardio: [CardioRecord]) -> Double {
        guard let start = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start else { return 0 }
        let s = sets.filter { $0.date >= start }.reduce(0) { $0 + $1.kcal }
        let c = cardio.filter { $0.date >= start }.reduce(0) { $0 + $1.kcal }
        return s + c
    }

    static func distanceToday(_ cardio: [CardioRecord]) -> Double {
        cardio.filter { Calendar.current.isDateInToday($0.date) }.reduce(0) { $0 + $1.distanceKM }
    }

    static func trainedDays(_ sets: [WorkoutSet], _ cardio: [CardioRecord], year: Int = Calendar.current.component(.year, from: Date())) -> Set<Int> {
        var result = Set<Int>()
        let cal = Calendar.current
        for s in sets where cal.component(.year, from: s.date) == year { result.insert(cal.ordinality(of: .day, in: .year, for: s.date)!) }
        for c in cardio where cal.component(.year, from: c.date) == year { result.insert(cal.ordinality(of: .day, in: .year, for: c.date)!) }
        return result
    }
}
