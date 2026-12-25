import Foundation
#if !os(watchOS)
import os
import StoreKit

/// 免费下载 + ¥2 非消耗型买断永久。不是订阅。
@MainActor
final class PurchaseManager: ObservableObject {
    static let productID = "com.fitduo.xingdongpai.pro"
    private static let logger = Logger(subsystem: "com.fitduo.xingdongpai", category: "StoreKit")
    private static let storeUnavailable = "暂时无法连接 App Store，请稍后重试"

    @Published var product: Product?
    @Published var isPro = false
    @Published var message = ""
    @Published var busy = false
    @Published var productLoadFailed = false

    /// 商店页展示的买断价格：正式上架仅中国区（CN¥2.00）。CI 截图跑在美区模拟器上会拿到 $0.99，
    /// 截图模式（-shot）统一显示 ¥2.00，与用户实际看到的价格一致。
    var displayPriceText: String {
        if ProcessInfo.processInfo.arguments.contains("-shot") { return "¥2.00" }
        return product?.displayPrice ?? "¥2.00"
    }

    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = Task.detached { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refresh()
            }
        }
    }

    deinit { updatesTask?.cancel() }

    func loadProduct() async {
        do {
            let products = try await Product.products(for: [Self.productID])
            if let p = products.first {
                product = p
                productLoadFailed = false
                Self.logger.info("StoreKit product loaded: \(p.id, privacy: .public) price=\(p.displayPrice, privacy: .public)")
            } else {
                product = nil
                productLoadFailed = true
                message = Self.storeUnavailable
                Self.logger.error("StoreKit Product.products(for:) returned empty for \(Self.productID, privacy: .public). 检查 ASC 内购是否随 App 版本提交并获批、价格与地区是否可用、付费应用协议是否生效")
            }
        } catch {
            product = nil
            productLoadFailed = true
            message = Self.storeUnavailable
            Self.logger.error("StoreKit Product.products(for:) failed for \(Self.productID, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    func load() async {
        await loadProduct()
        await refresh()
    }

    func refresh() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID {
                unlocked = true
                break
            }
        }
        isPro = unlocked
    }

    func purchase() async {
        guard !busy else { return }
        busy = true
        message = ""
        defer { busy = false }
        // 商品信息可能因网络或商店缓存尚未加载：点购买时再取一次，拿不到就明确告诉用户
        if product == nil { await loadProduct() }
        guard let product else {
            if message.isEmpty {
                message = Self.storeUnavailable
                Self.logger.error("StoreKit purchase aborted: product unavailable for \(Self.productID, privacy: .public)")
            }
            return
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    isPro = true
                    await transaction.finish()
                    message = "已解锁专业版，感谢支持！"
                    Self.logger.info("StoreKit purchase verified: \(transaction.id, privacy: .public)")
                case .unverified(let transaction, let verificationError):
                    message = "购买未能验证，请联系支持。"
                    Self.logger.error("StoreKit purchase unverified: \(transaction.id, privacy: .public) reason=\(verificationError.localizedDescription, privacy: .public)")
                }
            case .userCancelled:
                message = "已取消购买。"
                Self.logger.info("StoreKit purchase userCancelled")
            case .pending:
                message = "购买待处理，等待 Apple 或家长批准后可继续。"
                Self.logger.info("StoreKit purchase pending")
            @unknown default:
                message = "购买状态未知，请稍后重试。"
                Self.logger.warning("StoreKit purchase returned unknown result")
            }
        } catch {
            message = Self.message(for: error)
            Self.logger.error("StoreKit purchase failed for \(Self.productID, privacy: .public): \(String(describing: error), privacy: .public)")
        }
    }

    func restore() async {
        guard !busy else { return }
        busy = true
        message = ""
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refresh()
            message = isPro ? "已恢复专业版。" : "未找到可恢复的购买。"
            Self.logger.info("StoreKit restore finished: isPro=\(self.isPro, privacy: .public)")
        } catch {
            message = "恢复购买失败，\(Self.message(for: error))"
            Self.logger.error("StoreKit AppStore.sync failed: \(String(describing: error), privacy: .public)")
        }
    }

    private static func message(for error: Error) -> String {
        if let skError = error as? StoreKitError {
            switch skError {
            case .userCancelled:
                return "已取消购买。"
            case .notAvailableInStorefront:
                return "当前 App Store 地区暂不支持此内购，请稍后重试。"
            case .networkError:
                return storeUnavailable
            case .systemError:
                return "系统支付服务异常，请稍后重试。"
            case .notEntitled:
                return "当前 Apple ID 无购买权限，请检查屏幕使用时间或家长控制设置。"
            case .unsupported, .invalidPresentationContext:
                return "当前设备或环境不支持完成购买，请稍后重试。"
            @unknown default:
                return "购买失败：\(skError.localizedDescription)"
            }
        }
        return "购买失败：\(error.localizedDescription)"
    }
}
#endif
