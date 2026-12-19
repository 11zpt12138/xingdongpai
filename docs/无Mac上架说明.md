# 没有 Mac 怎么上架（小白版）

结论：**可以，不需要买 Mac**。Xcode 只能在 macOS 跑，但你可以用 GitHub Actions 的 macOS runner。仓库按你的要求设为**私有（仅你可见）**；私有仓库的 macOS 分钟按 10 倍折算计费，免费账户每月约 200 分钟，日常几次构建够用。

本仓库已经内置了这条流水线：`.github/workflows/appstore.yml`。  
代码、签名脚本、Fastlane 配置、商品文案、隐私链接、图标都准备好了。

---

## 一、参考的开源项目

| 项目 | 作用 | 链接 |
|---|---|---|
| ios-builder | Go 写的 CLI，从 Windows/Linux 调 GitHub Actions 构建 iOS，支持签名/上传/提交 | https://github.com/MobAI-App/ios-builder |
| glyphstorm | 真实案例：完全在 Windows 编写、由 GitHub Actions 构建签名并上架的 iOS App | https://github.com/Mattbusel/glyphstorm |
| Slipway | Fastlane + GitHub Actions 自动化发布工具包 | https://github.com/a7t-ai/slipway |

本项目的工作流借鉴了 glyphstorm 的实战配置，并改成「型动派」专用。

---

## 二、你只准备三样东西

1. **GitHub 账号**（仓库设为 Private 仅你可见；macOS 分钟按 10 倍计费）
2. **Apple Developer Program**（$99/年，必须，苹果不绕过）
3. **Windows 上装好**：Git、GitHub CLI (`gh`)、Python 3

---

## 三、第一步：创建 App Store Connect API Key

登录 App Store Connect → **Users and Access** → **Integrations** → **App Store Connect API** → 点 **+** 生成密钥：

- 角色选 **Admin**
- 下载 `AuthKey_XXXXXXXX.p8`（**只能下载一次**）
- 记下 **Key ID** 和 **Issuer ID**

---

## 四、第二步：一键初始化签名与商品

打开 PowerShell / Git Bash，进入工程目录：

```bash
cd XingDongPai-App
scripts\setup_signing.bat
```

脚本会依次：

1. 安装 Python 依赖
2. 检查 `gh auth login`
3. 提示你输入 Key ID / Issuer ID / .p8 路径 / Team ID
4. 把密钥写入 GitHub Secrets
5. **只创建一次**分发证书并导入 GitHub Secrets
6. 注册两个 Bundle ID
7. 尝试创建 App 记录、推送 Name/Subtitle/Description/Keywords/URL
8. 创建 ¥2 非消耗型内购商品

如果第 7 步返回 403（苹果有时不允许 API 创建 App 记录），你只需到 App Store Connect 网页手动 **New App**，Bundle ID 填 `com.fitduo.xingdongpai`，然后重新运行：

```bash
python Store/asc.py push-metadata
python Store/asc.py create-iap
```

---

## 五、第三步：Developer 后台勾一个能力

到 developer.apple.com → Certificates, Identifiers & Profiles → Identifiers：

- `com.fitduo.xingdongpai`
- `com.fitduo.xingdongpai.watch`

分别勾选 **HealthKit** capability，保存。

> 这一步 API 做不了，只能网页点一次。其他都不用管。

---

## 六、第四步：推送代码到 GitHub

```bash
git init
git add .
git commit -m "xingdongpai native app"
gh repo create xingdongpai --public --source=. --push
```

注意：仓库已按要求设为 **Private**（仅你可见）。私有仓库的 macOS runner 按分钟计费，请留意免费额度；若想省费用可临时改 Public，但源码会公开，需自行权衡。  
`.p8`、`.p12`、密码都只在 GitHub Secrets，代码里没有。

---

## 七、第五步：跑流水线

```bash
# 1. 编译检查（约 2 分钟）
gh workflow run appstore.yml -f action=compile

# 2. 生成截图（约 5 分钟）
gh workflow run appstore.yml -f action=screenshots
gh run download   # 下载 screenshots artifact，把 PNG 放到 fastlane/screenshots/zh-Hans/

# 3. 上传但不提交审核（强烈建议先做）
gh workflow run appstore.yml -f action=dry_run

# 4. 确认 App Store Connect 里商品页没问题后，提交审核
gh workflow run appstore.yml -f action=release
```

每次运行后看进度：

```bash
gh run list
gh run watch
```

---

## 八、常见报错

- **Your team has no devices…**：说明走了自动签名。本仓库已改成手动签名 + App Store profile，不应出现。
- **MAC verification failed during PKCS12 import**：证书不是旧格式。用本仓库 `signing.py` 生成的 `.p12` 就是旧格式。
- **403 on POST /v1/apps**：苹果不允许 API 建 App 记录，按第四节手动 New App。
- **Missing screenshots**：先跑 `screenshots`，把 PNG 放进 `fastlane/screenshots/zh-Hans/` 再跑 `dry_run`。
- **2.1 Information Needed**（新账号首审常见）：按 App Review 要求补一段 App 录屏即可。

---

一句话：**你注册/付费/建 API Key，剩下签名、编译、上传、提交全在 GitHub 云 Mac 上自动完成。**
