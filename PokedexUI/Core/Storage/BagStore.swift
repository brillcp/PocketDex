import Foundation
import SwiftData
import PokeBattleKit

/// What's in "My bag", kept between launches.
@MainActor
protocol BagStoring {
    /// The saved bag as a battle starts with it: only the items usable in
    /// battle (PokeBattleKit's `BattleBag` drops the rest).
    func battleBag() -> BattleBag
    /// How many of `itemName` are in the bag.
    func count(of itemName: String) -> Int
    /// Puts `count` of `itemName` in the bag, as a purchase, a starting
    /// item or a drop does.
    func add(_ itemName: String, count: Int)
    /// Takes one `itemName` out; its entry goes with the last one. Returns
    /// whether there was one to take.
    @discardableResult
    func remove(_ itemName: String) -> Bool
}

/// The player's money, kept between launches.
@MainActor
protocol WalletStoring {
    var money: Int { get }
    /// Adds `amount`, such as a win's prize money.
    func earn(_ amount: Int)
    /// Takes `amount` if there's that much. Returns whether it did.
    @discardableResult
    func spend(_ amount: Int) -> Bool
}

/// `BagStoring` and `WalletStoring` on the app's SwiftData store, through
/// the main context: a `BagItem` row per item, and the one `Wallet` row.
@MainActor
struct BagStore: BagStoring, WalletStoring {
    let modelContext: ModelContext

    func battleBag() -> BattleBag {
        BattleBag(entries: entries())
    }

    func count(of itemName: String) -> Int {
        entry(itemName)?.quantity ?? 0
    }

    func add(_ itemName: String, count: Int) {
        guard count > 0 else { return }
        if let entry = entry(itemName) {
            entry.quantity += count
        } else {
            modelContext.insert(BagItem(itemName: itemName, quantity: count))
        }
        try? modelContext.save()
    }

    @discardableResult
    func remove(_ itemName: String) -> Bool {
        guard let entry = entry(itemName) else { return false }
        if entry.quantity > 1 {
            entry.quantity -= 1
        } else {
            modelContext.delete(entry)
        }
        try? modelContext.save()
        return true
    }

    var money: Int {
        Wallet.money(in: wallets())
    }

    func earn(_ amount: Int) {
        guard amount > 0 else { return }
        if let wallet = wallet() {
            wallet.money += amount
        } else {
            modelContext.insert(Wallet(money: amount))
        }
        try? modelContext.save()
    }

    @discardableResult
    func spend(_ amount: Int) -> Bool {
        guard amount >= 0, let wallet = wallet(), wallet.money >= amount else { return false }
        wallet.money -= amount
        try? modelContext.save()
        return true
    }
}

// MARK: - Private
private extension BagStore {
    func entries() -> [BagItem] {
        (try? modelContext.fetch(FetchDescriptor<BagItem>())) ?? []
    }

    func entry(_ itemName: String) -> BagItem? {
        let descriptor = FetchDescriptor<BagItem>(predicate: #Predicate { $0.itemName == itemName })
        return try? modelContext.fetch(descriptor).first
    }

    func wallets() -> [Wallet] {
        (try? modelContext.fetch(FetchDescriptor<Wallet>())) ?? []
    }

    func wallet() -> Wallet? {
        wallets().first
    }
}

extension BattleBag {
    /// The battle bag for the saved `entries`: the items usable in battle.
    init(entries: [BagItem]) {
        self.init(Dictionary(entries.map { ($0.itemName, $0.quantity) }, uniquingKeysWith: +))
    }
}
