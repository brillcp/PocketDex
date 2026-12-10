import Foundation

/// What a new player starts with, given with their starter: some money,
/// and a few Poké Balls and Potions so the first catches don't need the
/// shop.
enum StartingKit {
    static let money = 3000
    static let items = ["poke-ball": 5, "potion": 3]

    /// Puts the kit in `bag` and `wallet`.
    @MainActor
    static func give(to bag: any BagStoring, wallet: any WalletStoring) {
        wallet.earn(money)
        for (item, count) in items {
            bag.add(item, count: count)
        }
    }
}
