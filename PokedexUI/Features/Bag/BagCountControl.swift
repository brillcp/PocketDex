import SwiftUI
import SwiftData

/// Round minus and plus around how many of an item are in "My bag": minus
/// sells one back to the shop at half its price, plus buys one, with a
/// floating "-1" or "+1" for each. Reads the bag and the money live; the
/// count rolls to its new value. Either button dims when the shop won't
/// take part: an item it doesn't sell, or money that falls short.
struct BagCountControl: View {
    @Environment(\.viewModels) private var viewModels
    @Query private var bag: [BagItem]
    /// Read so plus follows the money as it changes.
    @WalletMoney private var money: Int
    @State private var popups = FloatingPopupStack()

    let itemName: String

    var body: some View {
        HStack(spacing: DesignKit.Spacing.Primitive.s12) {
            Button(action: sell) {
                roundIcon("minus")
            }
            .accessibilityLabel("myBag.sell")
            .disabled(!canSell)
            .opacity(canSell ? 1 : Opacity.disabled)

            Text("battle.bag.count \(count)")
                .font(.pixel12)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .contentTransition(.numericText(value: Double(count)))
                .animation(DesignKit.Animation.Primitive.easeInOut20, value: count)
                .overlay {
                    FloatingValuePopups(popups: popups.popups)
                }

            Button(action: buy) {
                roundIcon("plus")
            }
            .accessibilityLabel("myBag.buy")
            .disabled(!canBuy)
            .opacity(canBuy ? 1 : Opacity.disabled)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(trigger: count) { old, new in
            new > old ? .increase : .decrease
        }
    }
}

// MARK: - Private
private extension BagCountControl {
    var shop: Shop { viewModels.shop() }

    var count: Int {
        bag.first { $0.itemName == itemName }?.quantity ?? 0
    }

    var canSell: Bool {
        count > 0 && shop.sellingPrice(of: itemName) != nil
    }

    var canBuy: Bool {
        guard let price = shop.price(of: itemName) else { return false }
        return money >= price
    }

    func roundIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 12, weight: .bold))
            .frame(width: DesignKit.Spacing.Primitive.s24, height: DesignKit.Spacing.Primitive.s24)
            .background(.quinary, in: .circle)
            .contentShape(.circle)
    }

    func buy() {
        guard shop.buy(itemName) else { return }
        popups.show("+1", color: .green)
    }

    func sell() {
        popups.show("-1", color: Color.pokedexRed)
        withAnimation(DesignKit.Animation.Primitive.easeInOut25) {
            _ = shop.sell(itemName)
        }
    }
}
