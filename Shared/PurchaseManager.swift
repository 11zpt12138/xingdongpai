import Foundation
#if !os(watchOS)
import StoreKit

/// 免费下载 + ¥2 非消耗型买断永久。不是订阅。
@MainActor
final class PurchaseManager: ObservableObject {
    static let productID = "com.fitduo.xingdongpai.pro"

    @Published var product: Product?
    @Published var isPro = false
    @Published var message = ""
    @Published var busy = false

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
        if let p = try? await Product.products(for: [Self.productID]).first {
            product = p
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
        busy = true
        message = ""
        defer { busy = false }
        // 商品信息可能因网络或商店缓存尚未加载：点购买时再取一次，拿不到就明确告诉用户
        if product == nil { await loadProduct() }
        guard let product else {
            message = "暂时无法获取商品信息，请检查网络后重试。"
            return
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    isPro = true
                    await transaction.finish()
                    message = "已解锁专业版，感谢支持！"
                } else {
                    message = "购买未能验证，请联系支持。"
                }
            case .userCancelled:
                message = "已取消购买。"
            case .pending:
                message = "购买待处理，稍后会自动解锁。"
            @unknown default:
                message = "购买状态未知。"
            }
        } catch {
            message = "购买失败：\(error.localizedDescription)"
        }
    }

    func restore() async {
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        message = isPro ? "已恢复专业版。" : "未找到可恢复的购买。"
    }
}
#endif
