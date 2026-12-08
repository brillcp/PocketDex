import Foundation
import SwiftData
import PokeBattleKit

/// The player's own data, kept between launches: what's in "My bag", which
/// Pokémon are on "My team", and which have been caught. One place for it,
/// so screens and battles don't each write to SwiftData their own way.
@MainActor
protocol TrainerStoring {
    /// The saved bag as a battle starts with it: only the items usable in
    /// battle (PokeBattleKit's `BattleBag` drops the rest).
    func battleBag() -> BattleBag
    /// Adds one `itemName` to the bag. Any item can go in, as many as you
    /// like.
    func addToBag(_ itemName: String)
    /// Takes one `itemName` out; its entry goes with the last one.
    func removeFromBag(_ itemName: String)

    /// Whether the Pokémon with `id` is on "My team".
    func isOnTeam(_ id: Int) -> Bool
    /// Adds the Pokémon with `id` to "My team", or removes it. Returns
    /// whether it's on the team now.
    @discardableResult
    func toggleTeam(_ id: Int) -> Bool

    /// Whether the Pokémon with `id` has been caught.
    func isCaught(_ id: Int) -> Bool
    /// Records a catch of the Pokémon with `id` in the Pokédex.
    func markCaught(_ id: Int)
}

/// `TrainerStoring` on the app's SwiftData store, through the main context:
/// `BagItem` rows for the bag, and the `isBookmarked` and `isCaught` flags
/// on `Pokemon` for the team and catches.
@MainActor
struct TrainerStore: TrainerStoring {
    let modelContext: ModelContext

    func battleBag() -> BattleBag {
        BattleBag(entries: bagEntries())
    }

    func addToBag(_ itemName: String) {
        if let entry = bagEntries().first(where: { $0.itemName == itemName }) {
            entry.quantity += 1
        } else {
            modelContext.insert(BagItem(itemName: itemName, quantity: 1))
        }
        try? modelContext.save()
    }

    func removeFromBag(_ itemName: String) {
        guard let entry = bagEntries().first(where: { $0.itemName == itemName }) else { return }
        if entry.quantity > 1 {
            entry.quantity -= 1
        } else {
            modelContext.delete(entry)
        }
        try? modelContext.save()
    }

    func isOnTeam(_ id: Int) -> Bool {
        pokemon(id)?.isBookmarked ?? false
    }

    @discardableResult
    func toggleTeam(_ id: Int) -> Bool {
        guard let pokemon = pokemon(id) else { return false }
        pokemon.isBookmarked.toggle()
        try? modelContext.save()
        return pokemon.isBookmarked
    }

    func isCaught(_ id: Int) -> Bool {
        pokemon(id)?.isCaught ?? false
    }

    func markCaught(_ id: Int) {
        guard let pokemon = pokemon(id), !pokemon.isCaught else { return }
        pokemon.isCaught = true
        try? modelContext.save()
    }
}

// MARK: - Private
private extension TrainerStore {
    func bagEntries() -> [BagItem] {
        (try? modelContext.fetch(FetchDescriptor<BagItem>())) ?? []
    }

    /// Re-fetched by id each time rather than held on to.
    func pokemon(_ id: Int) -> Pokemon? {
        let descriptor = FetchDescriptor<Pokemon>(predicate: #Predicate { $0.id == id })
        return try? modelContext.fetch(descriptor).first
    }
}

extension BattleBag {
    /// The battle bag for the saved `entries`: the items usable in battle.
    init(entries: [BagItem]) {
        self.init(Dictionary(entries.map { ($0.itemName, $0.quantity) }, uniquingKeysWith: +))
    }
}
