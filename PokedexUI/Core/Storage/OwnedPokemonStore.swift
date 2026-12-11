import Foundation
import SwiftData
import PokeBattleKit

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
    /// Lets `pokemon` go: it's no longer the player's. Its species stays
    /// caught in the Pokédex.
    func release(_ pokemon: OwnedPokemon)
    /// Keeps `combatant`'s HP and status on `pokemon`: how it left a
    /// battle, or after an item.
    func keepCondition(of pokemon: OwnedPokemon, from combatant: Combatant)
    /// Heals `pokemon` to full HP with no status, fainted ones too, as at
    /// the Healing Center (`HealingCenter` decides which, and the price).
    func heal(_ pokemon: [OwnedPokemon])
}

/// `OwnedPokemonStoring` on the app's SwiftData store, through the main
/// context: `OwnedPokemon` rows, and the `isCaught` flag on the species a
/// new or evolved Pokémon belongs to.
@MainActor
struct OwnedPokemonStore: OwnedPokemonStoring {
    let modelContext: ModelContext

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
        let learnset = SpeciesStore(modelContext: modelContext).species(id: pokemon.speciesID)?.learnset ?? Learnset([])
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

    func release(_ pokemon: OwnedPokemon) {
        modelContext.delete(pokemon)
        try? modelContext.save()
    }

    func keepCondition(of pokemon: OwnedPokemon, from combatant: Combatant) {
        pokemon.keepCondition(of: combatant)
        try? modelContext.save()
    }

    func heal(_ pokemon: [OwnedPokemon]) {
        pokemon.forEach { $0.heal() }
        try? modelContext.save()
    }
}
