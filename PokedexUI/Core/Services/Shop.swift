import Foundation
import PokeBattleKit

/// Buying and selling items with the player's money, as in the games'
/// Market: an item sells at its price, and the shop buys it back at
/// half.
///
/// Only items a battle can use are sold, since those are the only ones a
/// bag holds any use for. Prices are PokeBattleKit's own
/// (`BattleItem.price`), never PokeAPI's, so the economy stays in numbers
/// the app controls. Treasures (PokeBattleKit's
/// `Treasure`: Nuggets, Pearls and the like) are bought back for half
/// their worth, but never sold.
@MainActor
struct Shop {
    let bag: any BagStoring
    let wallet: any WalletStoring

    /// What `itemName` costs, or `nil` when the shop doesn't sell it (not
    /// a battle item, or one no shop sells, like the Master Ball).
    func price(of itemName: String) -> Int? {
        BattleItem.named(itemName)?.price
    }

    /// What the shop pays for one `itemName`: half its price, or half a
    /// treasure's worth; `nil` for anything else.
    func sellingPrice(of itemName: String) -> Int? {
        (price(of: itemName) ?? Treasure.price(of: itemName)).map { $0 / 2 }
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

