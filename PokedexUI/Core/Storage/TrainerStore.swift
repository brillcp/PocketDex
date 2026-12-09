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

/// The Pokémon the player owns: their starter and catches, with their
/// levels, experience and moves (`OwnedPokemon`).
@MainActor
protocol OwnedPokemonStoring {
    /// Every Pokémon the player owns, oldest first.
    func ownedPokemon() -> [OwnedPokemon]
    /// Adds a Pokémon of `species` at `level` (the starter, or a catch) and
    /// records the species as caught. Returns it.
    @discardableResult
    func addPokemon(_ species: Pokemon, level: Int) -> OwnedPokemon
    /// Gives `pokemon` `points` of experience, teaching it its species' moves
    /// on the way. Returns what changed, or `nil` when the level stays.
    @discardableResult
    func awardExperience(_ points: Int, to pokemon: OwnedPokemon) -> OwnedPokemon.Growth?
    /// Turns `pokemon` into `species` and records that species as caught.
    /// Returns the moves it learned by evolving.
    @discardableResult
    func evolve(_ pokemon: OwnedPokemon, into species: Pokemon) -> [String]
    /// Sets the moves `pokemon` takes into battle (up to four learned ones).
    func setCarriedMoves(_ moves: [String], for pokemon: OwnedPokemon)
}

/// `TrainerStoring` and `OwnedPokemonStoring` on the app's SwiftData store,
/// through the main context: `BagItem` rows for the bag, the `isBookmarked`
/// and `isCaught` flags on `Pokemon` for the team and catches, and
/// `OwnedPokemon` rows for the player's Pokémon.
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

extension TrainerStore: OwnedPokemonStoring {
    func ownedPokemon() -> [OwnedPokemon] {
        let descriptor = FetchDescriptor<OwnedPokemon>(sortBy: [SortDescriptor(\.caughtAt)])
        return (try? modelContext.fetch(descriptor)) ?? []
    }

    @discardableResult
    func addPokemon(_ species: Pokemon, level: Int) -> OwnedPokemon {
        let pokemon = OwnedPokemon(species: species, level: level)
        modelContext.insert(pokemon)
        species.isCaught = true
        try? modelContext.save()
        return pokemon
    }

    @discardableResult
    func awardExperience(_ points: Int, to pokemon: OwnedPokemon) -> OwnedPokemon.Growth? {
        let learnset = self.pokemon(pokemon.speciesID)?.learnset ?? Learnset([])
        let growth = pokemon.gain(points, learnset: learnset)
        try? modelContext.save()
        return growth
    }

    @discardableResult
    func evolve(_ pokemon: OwnedPokemon, into species: Pokemon) -> [String] {
        let learned = pokemon.evolve(into: species)
        species.isCaught = true
        try? modelContext.save()
        return learned
    }

    func setCarriedMoves(_ moves: [String], for pokemon: OwnedPokemon) {
        pokemon.carry(moves)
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
