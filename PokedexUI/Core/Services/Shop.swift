import Foundation
import PokeBattleKit

/// Buying and selling items with the player's money, as in the games'
/// Market: an item sells at its price, and the shop buys it back at
/// half.
///
/// Only items a battle can use are sold, since those are the only ones a
/// bag holds any use for. The price is PokeAPI's per-game one where it has
/// one (`prices`), otherwise PokeBattleKit's `BattleItem.price`, since
/// PokeAPI is still filling its prices in.
@MainActor
struct Shop {
    let bag: any BagStoring
    let wallet: any WalletStoring
    let prices: any ItemPricing

    /// What `itemName` costs, or `nil` when the shop doesn't sell it (not
    /// a battle item, or one no shop sells, like the Master Ball).
    func price(of itemName: String) -> Int? {
        guard let item = BattleItem.named(itemName) else { return nil }
        if let price = prices.price(of: itemName), price > 0 {
            return price
        }
        return item.price
    }

    /// What the shop pays for one `itemName`: half its price, or `nil`
    /// when it isn't sold.
    func sellingPrice(of itemName: String) -> Int? {
        price(of: itemName).map { $0 / 2 }
    }

    /// Whether the player has the money for `count` of `itemName`.
    func canAfford(_ itemName: String, count: Int = 1) -> Bool {
        guard let price = price(of: itemName) else { return false }
        return wallet.money >= price * count
    }

    /// Buys `count` of `itemName` into the bag. Returns whether it did: not
    /// when it isn't sold or the money falls short.
    @discardableResult
    func buy(_ itemName: String, count: Int = 1) -> Bool {
        guard count > 0, let price = price(of: itemName), wallet.spend(price * count) else { return false }
        bag.add(itemName, count: count)
        return true
    }

    /// Sells `count` of `itemName` from the bag for half its price each.
    /// Returns whether it did: not when the bag has fewer or the shop
    /// doesn't buy it.
    @discardableResult
    func sell(_ itemName: String, count: Int = 1) -> Bool {
        guard count > 0, let money = sellingPrice(of: itemName), bag.count(of: itemName) >= count else { return false }
        for _ in 0..<count {
            bag.remove(itemName)
        }
        wallet.earn(money * count)
        return true
    }
}

/// Item prices from PokeAPI.
@MainActor
protocol ItemPricing {
    /// The price of `itemName`, or `nil` or 0 when PokeAPI has none.
    func price(of itemName: String) -> Int?
}
