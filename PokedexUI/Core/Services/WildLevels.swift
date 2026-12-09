import Foundation
import PokeBattleKit

/// The level a wild Pokémon is met at when it's battled from its Pokédex
/// page.
@MainActor
protocol WildLevelRolling {
    /// A level for a wild `pokemon`, picked at random in its species'
    /// natural range.
    func level(for pokemon: Pokemon) async -> Int
}

/// `WildLevelRolling` from PokeBattleKit's `WildLevel`: the range comes
/// from where the species stands in its evolution chain, its base stat
/// total and whether it's legendary or mythical, never from the player's
/// Pokémon.
///
/// A form (Mega Charizard X) is placed by its base species. A species whose
/// chain can't be loaded, or doesn't list it, is placed by its base stats
/// alone, like a species without an evolution line.
@MainActor
struct WildLevels: WildLevelRolling {
    let evolutionService: EvolutionServiceProtocol

    func level(for pokemon: Pokemon) async -> Int {
        var generator = SystemRandomNumberGenerator()
        return WildLevel.roll(in: await range(for: pokemon), using: &generator)
    }

    /// The levels a wild `pokemon` is met at.
    func range(for pokemon: Pokemon) async -> ClosedRange<Int> {
        WildLevel.range(
            stage: await stage(of: pokemon) ?? .noLine,
            baseStatTotal: pokemon.stats.map(\.baseStat).reduce(0, +),
            isLegendary: pokemon.isLegendary || pokemon.isMythical
        )
    }
}

// MARK: - Private
private extension WildLevels {
    func stage(of pokemon: Pokemon) async -> WildLevel.Stage? {
        guard let chainId = pokemon.evolutionChainId,
              let chain = try? await evolutionService.requestChain(id: chainId)
        else { return nil }
        let name = pokemon.name.lowercased()
        for candidate in [name] + PokemonForms.baseNames(of: name) {
            if let stage = chain.wildStage(of: candidate) { return stage }
        }
        return nil
    }
}
