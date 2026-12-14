import Foundation
import Observation
import PokeBattleKit

/// Drives `MarketView`: the Market, as in the games. Buy lists every
/// item the shop sells; Sell lists what "My bag" holds that the shop buys
/// back, at half the price: those, and treasures. Choosing an item asks how many, with the
/// total, before the money changes hands.
@MainActor
@Observable
final class MarketViewModel: Identifiable {
    enum Mode: Hashable, CaseIterable {
        case buy
        case sell
    }

    /// The most of one item bought at once, as in the games.
    static let maxQuantity = 99

    private let shop: Shop
    /// Every item the shop sells, in PokeBattleKit's order: healing,
    /// status cures, revives, stat boosts, then Poké Balls.
    private let stock: [String]
    /// Everything the shop buys back: its stock, then treasures, cheapest
    /// first.
    private let buysBack: [String]

    var mode: Mode = .buy
    /// The item being bought or sold, while its quantity is chosen.
    var chosen: String?
    /// How many of `chosen`.
    var quantity = 1
    /// The money, as of the last trade.
    private(set) var money = 0
    /// How many of each item are in the bag, as of the last trade.
    private(set) var counts: [String: Int] = [:]
    /// Trades made, for a haptic on each.
    private(set) var tradeCount = 0

    init(shop: Shop) {
        self.shop = shop
        self.stock = BattleItem.all.map(\.name).filter { shop.price(of: $0) != nil }
        self.buysBack = stock + Treasure.names
        refresh()
    }
}

// MARK: - Public functions
extension MarketViewModel {
    /// The items listed for `mode`: everything for sale, or what the bag
    /// has that the shop buys back.
    var itemNames: [String] {
        switch mode {
        case .buy: stock
        case .sell: buysBack.filter { count(of: $0) > 0 }
        }
    }

    /// The total for `quantity` of the chosen item.
    var total: Int {
        chosen.map { price(of: $0) * quantity } ?? 0
    }

    /// Whether `quantity` of the chosen item can be traded.
    var canConfirm: Bool {
        guard let chosen else { return false }
        return (1...max(1, maxQuantity(of: chosen))).contains(quantity) && isAvailable(chosen)
    }

    func count(of itemName: String) -> Int {
        counts[itemName] ?? 0
    }

    /// What one `itemName` costs to buy, or fetches when sold.
    func price(of itemName: String) -> Int {
        switch mode {
        case .buy: shop.price(of: itemName) ?? 0
        case .sell: shop.sellingPrice(of: itemName) ?? 0
        }
    }

    /// The most of `itemName` that can be traded: what the money buys (at
    /// most `maxQuantity`), or what the bag holds.
    func maxQuantity(of itemName: String) -> Int {
        switch mode {
        case .buy:
            let price = price(of: itemName)
            return price > 0 ? min(Self.maxQuantity, money / price) : 0
        case .sell:
            return count(of: itemName)
        }
    }

    /// Whether at least one `itemName` can be traded.
    func isAvailable(_ itemName: String) -> Bool {
        maxQuantity(of: itemName) > 0
    }

    /// Asks how many of `itemName`, starting at one.
    func choose(_ itemName: String) {
        guard isAvailable(itemName) else { return }
        quantity = 1
        chosen = itemName
    }

    func cancel() {
        chosen = nil
    }

    /// Buys or sells `quantity` of the chosen item. Returns whether it did.
    @discardableResult
    func confirm() -> Bool {
        guard let chosen, canConfirm else { return false }
        let traded = switch mode {
        case .buy: shop.buy(chosen, count: quantity)
        case .sell: shop.sell(chosen, count: quantity)
        }
        refresh()
        guard traded else { return false }
        tradeCount += 1
        self.chosen = nil
        return true
    }

    /// Reads the money and the bag again, as when the Mart comes back on
    /// screen after a battle.
    func refresh() {
        money = shop.wallet.money
        counts = Dictionary(buysBack.map { ($0, shop.bag.count(of: $0)) }, uniquingKeysWith: { first, _ in first })
    }
}
