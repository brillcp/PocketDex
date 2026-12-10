import Foundation
import PokeBattleKit

/// Buying and selling items with the player's money, as in the games'
/// Poké Mart: an item sells at its PokeAPI price, and the shop buys it
/// back at half.
///
/// Only items a battle can use are sold, since those are the only ones a
/// bag holds any use for; PokeAPI prices them at its `cost`.
@MainActor
struct Shop {
    let bag: any BagStoring
    let wallet: any WalletStoring
    let prices: any ItemPricing

    /// What `itemName` costs, or `nil` when the shop doesn't sell it.
    func price(of itemName: String) -> Int? {
        guard BattleItem.named(itemName) != nil,
              let price = prices.price(of: itemName), price > 0
        else { return nil }
        return price
    }

    /// What the shop pays for one `itemName`: half its price, or `nil`
    /// when it isn't sold.
    func sellingPrice(of itemName: String) -> Int? {
        price(of: itemName).map { $0 / 2 }
    }

    /// Whether the player has the money for one `itemName`.
    func canAfford(_ itemName: String) -> Bool {
        guard let price = price(of: itemName) else { return false }
        return wallet.money >= price
    }

    /// Buys one `itemName` into the bag. Returns whether it did: not when
    /// it isn't sold or the money falls short.
    @discardableResult
    func buy(_ itemName: String) -> Bool {
        guard let price = price(of: itemName), wallet.spend(price) else { return false }
        bag.add(itemName, count: 1)
        return true
    }

    /// Sells one `itemName` from the bag for half its price. Returns
    /// whether it did: not when the bag has none or the shop doesn't buy
    /// it.
    @discardableResult
    func sell(_ itemName: String) -> Bool {
        guard let money = sellingPrice(of: itemName), bag.remove(itemName) else { return false }
        wallet.earn(money)
        return true
    }
}

/// Item prices.
@MainActor
protocol ItemPricing {
    /// The price of `itemName`, or `nil` if it's unknown.
    func price(of itemName: String) -> Int?
}
