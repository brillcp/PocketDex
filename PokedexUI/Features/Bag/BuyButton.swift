import SwiftUI

/// Buys one of an item into "My bag" at its shop price, with a floating
/// "+1" for each purchase. Dimmed when the money falls short; absent for an
/// item the shop doesn't sell.
struct BuyButton: View {
    @Environment(\.viewModels) private var viewModels
    /// Read so the button follows the money as it changes.
    @WalletMoney private var money: Int
    @State private var boughtTick = 0
    @State private var popups = FloatingPopupStack()

    let itemName: String

    var body: some View {
        if let price = shop.price(of: itemName) {
            SecondaryCapsuleButton(
                icon: MyBag.icon,
                title: "money.amount \(price.pixelFormatted)",
                color: .white,
                isEnabled: money >= price,
                action: buy
            )
            .opacity(money >= price ? 1 : Opacity.disabled)
            .overlay(alignment: .top) {
                FloatingValuePopups(popups: popups.popups)
            }
            .sensoryFeedback(.success, trigger: boughtTick)
        }
    }
}

// MARK: - Private
private extension BuyButton {
    var shop: Shop { viewModels.shop() }

    func buy() {
        guard shop.buy(itemName) else { return }
        boughtTick += 1
        popups.show("+1", color: .green)
    }
}
