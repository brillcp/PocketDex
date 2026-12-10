import Foundation
import PokeBattleKit

/// Whether one of the player's Pokémon can evolve by level.
@MainActor
protocol EvolutionChecking {
    /// The species `pokemon` can evolve into at its level, or `nil`.
    func evolution(for pokemon: OwnedPokemon) async -> Pokemon?
}

/// `EvolutionChecking` from the species' evolution chain: the first
/// evolution by level-up whose level the Pokémon has reached (PokeBattleKit's
/// `LevelEvolution`). Evolutions by stone, trade or friendship aren't
/// offered yet.
@MainActor
struct LevelEvolutions: EvolutionChecking {
    let evolutionService: EvolutionServiceProtocol
    let species: any SpeciesLookup

    func evolution(for pokemon: OwnedPokemon) async -> Pokemon? {
        guard let current = species.species(id: pokemon.speciesID),
              let chainId = current.evolutionChainId,
              let chain = try? await evolutionService.requestChain(id: chainId)
        else { return nil }
        let options = chain.levelEvolutions(of: current.name.lowercased())
        guard let reached = LevelEvolution.reached(at: pokemon.level, among: options),
              let id = chain.speciesID(named: reached.species)
        else { return nil }
        return species.species(id: id)
    }
}
