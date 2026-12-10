import StoreKit
import SwiftUI

/// 인앱결제: 광고 제거(한 번 사면 계속 적용되는 비소모성 상품)
@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    static let removeAdsID = "com.countnemo.game.removeads"

    enum Notice: Equatable {
        case purchased
        case restored
        case nothingToRestore
        case unavailable
        case failed
        case pending
    }

    /// 광고 제거를 샀는가. 앱을 켜자마자 쓸 수 있게 마지막 값을 저장해 둔다
    @Published private(set) var adsRemoved = UserDefaults.standard.bool(forKey: "adsRemoved")
    @Published private(set) var product: Product?
    @Published private(set) var isBusy = false
    @Published var notice: Notice?

    private var updates: Task<Void, Never>?

    private init() {
        updates = Task { [weak self] in
            await self?.refreshEntitlement()
            await self?.loadProduct()
            // 다른 기기에서 샀거나 환불된 경우
            for await _ in Transaction.updates {
                await self?.refreshEntitlement()
            }
        }
    }

    /// 표시할 가격 (상품 정보를 아직 못 받았으면 nil)
    var price: String? { product?.displayPrice }

    func purchase() async {
        guard !isBusy else { return }
        if product == nil { await loadProduct() }
        guard let product else {
            notice = .unavailable
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                setAdsRemoved(true)
                notice = .purchased
            case .success(.unverified):
                notice = .failed
            case .pending:
                notice = .pending
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            notice = .failed
        }
    }

    func restore() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        try? await AppStore.sync()
        await refreshEntitlement()
        notice = adsRemoved ? .restored : .nothingToRestore
    }

    private func loadProduct() async {
        guard product == nil else { return }
        product = try? await Product.products(for: [Store.removeAdsID]).first
    }

    private func refreshEntitlement() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Store.removeAdsID, transaction.revocationDate == nil {
                owned = true
            }
        }
        setAdsRemoved(owned)
    }

    private func setAdsRemoved(_ value: Bool) {
        guard adsRemoved != value else { return }
        adsRemoved = value
        UserDefaults.standard.set(value, forKey: "adsRemoved")
    }
}
