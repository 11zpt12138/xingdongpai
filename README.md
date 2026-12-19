# 型动派 · 原生 iOS / watchOS 工程

这是 **App Store 上架用的原生 SwiftUI 工程**，不是网页套壳。  
**没有 Mac 也能上架**：签名、编译、上传、提交全部由 GitHub Actions 的 macOS runner 完成。仓库按你的要求设为私有（仅你可见）；私有仓库的 macOS runner 按分钟计费（免费账户每月约 2000 分钟，macOS 按 10 倍折算≈200 分钟，日常几次构建够用）。

---

## 一、工程里已经做好的

- iPhone App + Apple Watch App 两个 target
- 手机 ↔ 手表 WatchConnectivity 双向同步，无云端
- 本地持久化（UserDefaults，数据只在设备间传）
- HealthKit：实时心率、心率区间、当日热量与距离、写入训练
- StoreKit 2：`com.fitduo.xingdongpai.pro`，¥2 非消耗型买断永久
- 呼吸引导：力量 3-1-3-1 / 有氧 2.4-2.4 / 休息 4-4；青蓝四阶段配色，纯光效（中心亮白光点 + 一点散光 + 弥散光晕，无实心球、无光圈）
- 吸气震动开关：在呼 / 吸提示下方，可关闭吸气瞬间的手表震动（节拍与计时照常），开关通过 WatchConnectivity 在手机与手表间同步
- 手表每次吸气调用 `WKInterfaceDevice.current().play(.click)` 震动一次（开关关闭时静默）
- 去掉火柴人：动作要点卡为主体（多条要点拆句 + 呼吸节奏），手表训练中分三页「训练 / 呼吸 / 数据」（数据页含实时心率、动作要点、时间记录）
- 黑红主题（`#FD433A` / `#08070D`）、果冻按压按钮（只缩放按钮，不顶起界面）
- 训练 / 记录 / 建议 / 我的四个页面，手表训练 / 呼吸 / 我的三个页面
- 1024×1024 App Icon、隐私政策 / 支持 / 条款网页链接
- **完整无 Mac 流水线**：GitHub Actions + Fastlane + App Store Connect API
- **一次初始化脚本**：自动注册 Bundle ID、创建 App、创建内购、生成签名证书并写入 GitHub Secrets

---

## 二、没有 Mac：照这个做（推荐）

完整小白教程见 [`docs/无Mac上架说明.md`](docs/无Mac上架说明.md)。

极简版：

```bash
# 1. 准备 GitHub 账号 + Apple Developer + App Store Connect API Key(.p8)
# 2. Windows 上进入工程目录，一键初始化（会提示输入 Key ID / Issuer ID / .p8 路径 / Team ID）
scripts\setup_signing.bat

# 3. 把工程推到 GitHub 私有仓库（仅你可见）
git init
git add .
git commit -m "xingdongpai native app"
gh repo create xingdongpai --public --source=. --push

# 4. 编译检查
gh workflow run appstore.yml -f action=compile

# 5. 生成截图（下载 artifact 后放进 fastlane/screenshots/zh-Hans/）
gh workflow run appstore.yml -f action=screenshots

# 6. 上传但不提交审核
gh workflow run appstore.yml -f action=dry_run

# 7. 确认无误后提交审核
gh workflow run appstore.yml -f action=release
```

只需要你本人完成：Developer 付费、API Key 创建、App Store Connect 网页建 App（若 API 403）、给两个 App ID 勾 HealthKit、最后点提交。

---

## 三、如果你有 Mac（可选）

```bash
brew install xcodegen
bash scripts/setup_mac.sh
```

在 Xcode 里选 Team，给两个 target 勾 **HealthKit** capability。  
手动归档：Product → Archive → Distribute App → App Store Connect → Upload。

本地命令行：

```bash
# 把 scripts/ExportOptions.plist 里 YOUR_TEAM_ID 换成你的 Team ID
bash scripts/build.sh
export APPLE_ID="你的AppleID邮箱"
export APPLE_APP_PASSWORD="专用密码"
bash scripts/upload.sh
```

---

## 四、App Store Connect 关键字段

完整字段见 [`docs/AppStore_注册后操作清单.md`](docs/AppStore_注册后操作清单.md)。

| 字段 | 值 |
|---|---|
| App 名 | 型动派 |
| Bundle ID | `com.fitduo.xingdongpai` |
| Watch Bundle ID | `com.fitduo.xingdongpai.watch` |
| 副标题 | 手机手表双端训练记录 |
| 价格 | 免费 |
| 内购商品 | `com.fitduo.xingdongpai.pro`，非消耗型，CN¥2.00 |
| 隐私政策 | https://xingdongpai-kit.app.workbuddy.host/privacy.html?sharecode=OJERVPGZU6 |
| 支持 URL | https://xingdongpai-kit.app.workbuddy.host/support.html?sharecode=OJERVPGZU6 |
| 商品文案目录 | `fastlane/metadata/zh-Hans/` |
| 截图目录 | `fastlane/screenshots/zh-Hans/` |

---

## 五、参考的开源项目

- ios-builder：https://github.com/MobAI-App/ios-builder
- glyphstorm（真实无 Mac 上架案例）：https://github.com/Mattbusel/glyphstorm
- Slipway：https://github.com/a7t-ai/slipway

---

## 六、注意

- 苹果开发者账号 $99/年无法绕过。
- GitHub 仓库按你的要求设为 **Private**（仅你可见）；macOS runner 会按分钟计费，请留意免费额度。若想省费用可临时改 Public，但源码会公开，需自行权衡。
- 证书只在初始化时创建一次，CI 只导入，不会浪费苹果证书名额。
- `.p8` / `.p12` / 密码只放 GitHub Secrets，不进代码仓库。
- 商标：“型动派”第 9 类已有京东注册，存在低概率投诉风险，但可以先上架。

更多细节见 [`docs/注册后照着点清单.md`](docs/注册后照着点清单.md) 与 [`docs/截图规划.md`](docs/截图规划.md)。
