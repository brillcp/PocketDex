import SwiftData
import PokeBattleKit

/// Reads and edits "My bag" through the main `ModelContext`. Any item can
/// go in the bag, as many as you like; only the ones PokeBattleKit
/// supports make it into a battle.
@MainActor
struct MyBagStore {
    let modelContext: ModelContext

    /// The saved bag, as the bag a battle starts with: only the items
    /// usable in battle.
    func battleBag() -> BattleBag {
        BattleBag(entries: entries())
    }

    /// Adds one `itemName`.
    func add(_ itemName: String) {
        if let entry = entries().first(where: { $0.itemName == itemName }) {
            entry.quantity += 1
        } else {
            modelContext.insert(BagItem(itemName: itemName, quantity: 1))
        }
        try? modelContext.save()
    }

    /// Takes one `itemName` out; the entry goes when the last one does.
    func remove(_ itemName: String) {
        guard let entry = entries().first(where: { $0.itemName == itemName }) else { return }
        if entry.quantity > 1 {
            entry.quantity -= 1
        } else {
            modelContext.delete(entry)
        }
        try? modelContext.save()
    }
}

// MARK: - Private
private extension MyBagStore {
    func entries() -> [BagItem] {
        (try? modelContext.fetch(FetchDescriptor<BagItem>())) ?? []
    }
}

extension BattleBag {
    /// The battle bag for the saved `entries`: the items usable in battle.
    init(entries: [BagItem]) {
        self.init(Dictionary(entries.map { ($0.itemName, $0.quantity) }, uniquingKeysWith: +))
    }
}
