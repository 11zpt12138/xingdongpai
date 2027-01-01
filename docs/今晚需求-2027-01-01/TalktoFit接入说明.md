# TalktoFit 3D 动作库 · 接入说明（FR 健身记录 / XingDongPai-App）

整理时间：2027-01-01
适用：iOS App「FR 健身记录」1.1 起，用 TalktoFit 3D Exercises 替换 App 内原有的 3D 假人。

---

## 一、能不能商用：能

**结论：可以放心商用于你的 App（包括收费内购、上架 App Store）。**

依据（仓库原文，不是推测）：

- `LICENSE` 为 **MIT License**，Copyright (c) 2026 Mustafa Cihat Aykaş
  > Permission is hereby granted, free of charge, to any person obtaining a copy of this software … to deal in the Software **without restriction**, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, **and/or sell copies** …
- README 的 License 段写明：**"MIT, for the players, the exercises and the body models. Use it for anything, also in a commercial product."**
- `PROVENANCE.md` 交代了素材来源：动作是代码按关节角/足手位置算出来的（无视频、无动捕）；肌肉区域是照表面解剖画的；**人体模型和皮肤是作者自己的资产，由 Tripo 付费版生成**，因此一并被 MIT 覆盖。

MIT 是宽松许可，**不会要求你开源自己的 App 代码**。但有三条硬义务，必须做到：

| 义务 | 具体做法 |
| --- | --- |
| ① 附 TalktoFit 的版权与许可声明 | App 里放「开源许可」页，展示 `LICENSE-TalktoFit.txt` 全文；打包时该文件必须随包存在 |
| ② 器材网格另有许可 | `data/equipment/gym-*` 来自 gym3d（MIT, devteamdrew），`gym3d-LICENSE.txt` **必须随文件一起分发**，同样放许可页 |
| ③ 不得使用它的品牌 | TalktoFit 的名称与 Logo 不在授权范围，**不能拿来做你的 App 名、图标、宣传语** |

另外两点提醒（不是法律意见，是工程常识）：
- 许可里没有专利/商标授权，也没有担保（AS IS）。你用它的动作演示，出了运动伤害争议仍是你 App 自己的免责声明负责。
- 一旦你改了动作文件（改帧、改姿态），改动部分仍是你的，但原始许可声明不能删。

---

## 二、这个包里有什么

```
mannequin3d/
├── index.html              播放页（单动作、可嵌入，无侧边栏）
├── player.js               播放器（three.js 已打进去，约 600KB）
├── data/
│   ├── catalog.json        684 个动作的清单（名称/肌肉/常见错误）
│   ├── clips/              本包已带 21 个动作 × 男女两套 = 42 个动作文件
│   ├── rigs/               骨架（按需，本包 8 套）
│   ├── equipment/          器材网格（杠铃/卧推凳/绳索柱/腿举机等）
│   └── skins/              男女皮肤贴图
├── clips-index.json        本包 21 个动作的明细（帧数/骨架/器材/错误姿势 id）
├── MannequinWebView.swift  iOS 侧接入代码（WKWebView + 自定义 scheme）
├── copy-data.mjs           从仓库批量拷动作数据的脚本（扩量用）
├── LICENSE-TalktoFit.txt   必须随包分发
├── LICENSE-gym3d.txt       必须随包分发
└── 动作映射表.csv/.json     你 App 里 200 个动作 → 本库动作 的对照表
```

**体积**：本包约 24MB（21 个动作 × 2 性别）。全量 684 个动作男女各一份约 300MB，**不要全塞进 App**，按映射表挑你要的动作打包。

本包已带的 21 个动作（覆盖你 8 个部位）：

| 部位 | 动作 |
| --- | --- |
| 胸 | barbell-bench-press、machine-chest-press、cable-high-to-low-fly |
| 背 | underhand-barbell-row、cable-single-arm-underhand-grip-row |
| 肩 | seated-barbell-military-press、dumbbell-lateral-raise、dumbbell-front-raise |
| 臂 | barbell-curl、cable-rope-pushdown、dumbbell-concentration-curl |
| 腿 | barbell-squat、machine-leg-press、machine-seated-calf-raise、dumbbell-walking-lunges |
| 臀 | barbell-hip-thrust、cable-kickback |
| 核心 | hanging-leg-raise、kneeling-cable-crunch |
| 有氧 | burpee、jump-rope |

---

## 三、接进 App 的三步

### 第 1 步：把资源放进 bundle

把整个 `mannequin3d` 目录改名成 `Mannequin3D`，放进工程（**必须以文件夹形式引用，保留内部结构**），在 `project.yml` 里加：

```yaml
    sources:
      - path: Shared
      - path: iOS
      - path: Resources/Mannequin3D
        buildPhase: resources
      - path: Resources/Assets.xcassets
        buildPhase: resources
```

> 关键：`data/clips/*.bin` 这类文件如果被当成「零散资源」压平，播放器就会 404。xcodegen 的 `type: folder` 才是整目录拷贝：
> ```yaml
>       - path: Resources/Mannequin3D
>         type: folder
>         buildPhase: resources
> ```

### 第 2 步：把 `MannequinWebView.swift` 拷进 `iOS/`

它提供了：
- `MannequinSchemeHandler`：把 bundle 目录当成 `mannequin://app/` 虚拟站点，**页面里的 fetch 才能读到 data，不需要本地 HTTP 服务，也不会踩 file:// 的同源限制**
- `MannequinView`：SwiftUI 封装，用法一行：
  ```swift
  MannequinView(exerciseID: "barbell-bench-press", sex: .male, accent: Theme.accent)
      .frame(height: 260)
  ```

### 第 3 步：替换 `TrainDetailView` 里的假人

原来的假人视图（本地那份 `MannequinPlayerView`）整段换成 `MannequinView`，动作 id 用 `动作映射表.csv` 里查到的那一列。建议保留一层兜底：映射表里标「暂无对应」的动作，继续显示旧的静态图或转场动画，不要空白。

---

## 四、页面暴露给原生的接口（`window.mannequin`）

| 方法 | 说明 |
| --- | --- |
| `load(id, sex)` | 换动作，`sex` 为 `'male'` / `'female'` |
| `form('knees')` / `form(null)` | 切到某个常见错误姿势 / 回到正确姿势（错误 id 见 catalog 的 `mistakes`） |
| `speed(0.5)` | 0.1～1 慢放，看清发力细节 |
| `muscle(1)` | 只高亮第 1 块发力肌肉，`0` 恢复全身 |
| `info()` | 返回当前动作名、帧数、fps |
| `mistakes()` | 返回当前动作的错误姿势列表 `[{id,label,region}]` |

原生 → JS：`Coordinator.showMistake(_:) / setSpeed(_:) / selectMuscle(_:)`
JS → 原生：`window.webkit.messageHandlers.mannequin`，每 0.5 秒回一次 `{frame}`，页面就绪回 `{ready:true}`，出错回 `{error}`。**这个 frame 通道可以直接拿去和 Watch 的计时、Live Activity 对齐**。

URL 参数（`MannequinView` 已自动拼好）：`?ex=<动作id>&sex=male|female&accent=%2303D173&bg=%230B0F14&speed=0.5&compare=knees&muscle=1`

---

## 五、要更多动作怎么扩

1. `git clone https://github.com/cihataykas/talktofit-3d-exercises`（约 464MB）
2. 从 `动作映射表.csv` 里挑出你要的动作 id，写成 `ids.txt`（一行一个）
3. 执行：
   ```bash
   node copy-data.mjs ../talktofit-3d-exercises ./Resources/Mannequin3D/data ids.txt
   ```
   脚本会把这个动作**依赖的骨架和器材一并拷过去**，不会漏文件。

---

## 六、和你原来那个假人的差距（实测）

对上了你的吐槽：

| 你的问题 | 这套的表现 |
| --- | --- |
| 肌肉太假 | 人体是完整解剖模型（胸/背/三角/股四/腓肠都分块建模），发力肌群还能单独染色高亮，颜色是主题色，不像原来那种糊在一起的塑料感 |
| 和哑铃/杠铃交互太假 | **握持写在骨架里**，手脚直接吸附在杆上；杠铃、卧推凳、绳索柱、腿举机、军式凳都是真网格，不是贴图 |
| 穿模、不协调 | 每个动作都是按关节角和重心解算出来的，绝大多数姿态干净；作者自己承认的残留问题见下 |

作者写明的已知缺陷（我照抄，别指望它完美）：
1. 动作是按关键姿态插值算的，**快速发力会显得"软"**，波比、起身这类动作衔接略机械
2. **部分动作身体会陷进垫子/地面/自己几厘米**——穿模不会归零，但从"明显穿"变成"轻微穿"
3. **脚没有脚趾关节**（脚掌是一整块）
4. 肌肉颜色只表示"哪些肌肉在发力、大概多用力"，不是测量值

我自己实测补充两条：
5. 少数动作相机会把器材切边（例如 `barbell-hip-thrust` 左侧杠铃片出画）。要修就在页面里给 canvas 加一点外扩（改 `camera` 的 `width/radius`，或把 canvas 的 CSS 尺寸放大 5%～8%）
6. 深色背景 + 浅色人体对比最好；浅色背景下骨骼阴影层次会弱一些，建议 App 里保持深色底

---

## 七、还需要你拍板的

1. **映射表还有 26 条没定**（14 条待定/建议 + 有氧里的敏捷梯、户外跑走骑行等库里确实没有）。我建议：库里没有的，继续用你原来的静态图；有替代但含义有偏差的（例如"交替哑铃弯举"只能给交替锤式），**宁可标不存在，也不要用错动作**——健身 App 里动作错配比没有动画更糟。
2. 是否走原生 RealityKit 播放器？**不建议**：它要求 iOS 18 + RealityKit，你现在 deploymentTarget 是 17.0，抬上去会丢一批老机型。Web 播放器这条路和现有 WKWebView 方案完全兼容。
3. 1.1 是否就带上这套 3D？还是先只在 TestFlight 试一版看真机帧率（`player.js` 走 GPU，A12 以上应该稳，但必须真机验）。

---

## 八、许可页要放的两个文件

- `LICENSE-TalktoFit.txt`：TalktoFit 3D Exercises，MIT，Copyright (c) 2026 Mustafa Cihat Aykaş
- `LICENSE-gym3d.txt`：gym3d 器材网格，MIT，Copyright (c) 2026 devteamdrew
