# App Store Connect 注册后照着点清单

前提：你已完成 Apple Developer Program 注册（个人/公司均可），并收到付款成功邮件。

> 自动化说明：第 1–3 步大部分已由 `scripts/setup_signing.bat` + `Store/asc.py` 完成。  
> 你只需检查：协议/税表/银行卡、HealthKit capability、以及 API 403 时手动 New App。

---

## 0. 一次性协议（必须先做）

登录后到 **Agreements, Tax, and Banking**：

1. **Paid Applications Agreement** → Agree（填联系人、地址、电话）
2. **Tax forms** → 完成 W-8BEN（中国大陆个人开发者通常填这个）
3. **Banking** → 填银行卡，用于 ¥2 内购结算
4. 加入 **Small Business Program**（年营收 < 100 万美元可享 15% 佣金）

> 这些只能你本人填，别人不能代签。

---

## 1. 创建 App 记录

App Store Connect → **My Apps** → **+** → **New App**

| 字段 | 填写 |
|---|---|
| Platform | iOS |
| Name | 型动派 |
| Primary Language | 简体中文 |
| Bundle ID | `com.fitduo.xingdongpai` |
| SKU | `xingdongpai-001` |
| User Access | Full Access（默认） |

创建后进入 App 信息页。

---

## 2. App Information

- **Subtitle**：手机手表双端训练记录
- **Privacy Policy URL**：
  `https://xingdongpai-kit.app.workbuddy.host/privacy.html?sharecode=OJERVPGZU6`
- **Category**：Primary = Health & Fitness；Secondary = Lifestyle
- **License Agreement**：Use Standard License
- 其他保持默认

---

## 3. 创建内购商品

左侧 **In-App Purchases** → **+** → **Non-Consumable**

| 字段 | 值 |
|---|---|
| Reference Name | 专业版买断 |
| Product ID | `com.fitduo.xingdongpai.pro` |
| Display Name | 专业版 |
| Description | 一次购买永久解锁全年日历、训练推荐、动作细节与呼吸引导。不是订阅，不会自动续费。 |
| Price | CN¥2.00（中国区） |
| Review Screenshot | 上传购买页截图 |
| Notes for Review | 非消耗型买断，无订阅、无自动续费。 |

保存后状态应为 **Ready to Submit**。

---

## 4. App Privacy（隐私标签）

在 App 页面点 **App Privacy** → **Get Started**：

1. 是否收集数据 → **Yes**
2. 数据类型勾选：
   - **Health & Fitness** → Heart Rate / Workouts / Activity Data
   - 不勾选 Contact、Identifiers、Location、Usage Data 等
3. 对每项选：
   - Used to track you? **No**
   - Linked to you? **No**
   - Purpose → App Functionality
4. 是否第三方 SDK → **No**（本 App 没有广告/统计 SDK）
5. 隐私政策 URL 填上面的链接

> 实际行为：健康数据只在手机与手表之间用 WatchConnectivity 传输，不上传云端、不给第三方。

---

## 5. 上传构建

按 `README.md` 第三节在 Mac 归档上传。上传后等待 5–15 分钟处理。

回到 App Store Connect → **TestFlight** / **App Store** 标签，选中刚上传的 Build。

---

## 6. 截图

见 [`截图规划.md`](截图规划.md)。至少：

- iPhone 6.9 英寸：训练页 / 动作要点 / 呼吸页 / 记录日历 / 我的 / 购买页
- Apple Watch：训练页 / 呼吸页

---

## 7. App Review Information

- **Demo Account**：不需要（App 无登录系统）
- **Notes**：

```
型动派是一款纯本地训练记录 App。健康数据（心率、热量、距离）仅通过 WatchConnectivity 在用户的 iPhone 与 Apple Watch 之间传输，不上传服务器。
内购商品 com.fitduo.xingdongpai.pro 为非消耗型买断，¥2 永久解锁专业版，不是订阅、不会自动续费。
审核时可使用 StoreKit 沙盒测试账号验证购买与恢复购买。
```

- **Contact**：填你的姓名、邮箱、电话

---

## 8. Version Information

- Version：`1.0`
- Copyright：`2026 型动派`
- What's New：`首个版本，支持手机与手表双端训练记录。`

---

## 9. 提交

1. 顶部 **Add for Review**
2. App Review 选 **Manual**（可选）
3. Export Compliance：如果没用加密（本 App 没用）选 **No**
4. 点 **Submit for Review**

---

## 10. 审核被拒的常见应对

- **4.2 最低功能性**：说明原生 SwiftUI 实现、Watch 独立运行、HealthKit 实时心率；不要提网页原型。
- **5.1.1 数据收集**：指向隐私标签与隐私政策，强调本地存储 + 设备间传输。
- **3.1.1 内购**：强调非消耗型买断，功能边界见购买页文案。
- **商标投诉**：如果收到“型动派”商标异议，备用名为「型动派 Pro 训练」或「型动双端训练」。
