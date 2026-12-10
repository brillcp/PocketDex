import Foundation
import PokeBattleKit

/// What the player's Pokémon gained from one wild battle it won, or a
/// catch.
struct BattleReward {
    /// The Pokémon that fought, and the species it fought as.
    let pokemon: OwnedPokemon
    let species: Pokemon
    /// Experience points gained.
    let experience: Int
    /// Its level and experience before and after.
    let before: LevelProgress
    let after: LevelProgress
    /// Moves learned on the way, in the order learned.
    let newMoves: [String]
    /// The species it can evolve into now that a level-up reached that
    /// species' level; `nil` without a level-up.
    let evolution: Pokemon?

    var levelledUp: Bool { after.level > before.level }
}

/// Gives the player's Pokémon its experience for a win or a catch: the
/// Gen V formula times ``experienceMultiplier``, saved through the store,
/// which teaches it the moves it reaches on the way. Only the Pokémon that
/// fought gains any; a loss gives nothing.
@MainActor
struct BattleRewards {
    /// How much faster than the games Pokémon level up. Tuned in play.
    static let experienceMultiplier = 3.0

    let store: any OwnedPokemonStoring
    let evolutions: any EvolutionChecking

    /// Awards `pokemon`, of species `species`, the experience for beating
    /// or catching a wild `defeated` at `level`.
    func award(to pokemon: OwnedPokemon, of species: Pokemon, forDefeating defeated: Pokemon, at level: Int) async -> BattleReward {
        let before = pokemon.progress
        let experience = Experience.gained(
            baseExperience: defeated.baseExperience,
            level: level,
            winnerLevel: pokemon.level,
            multiplier: Self.experienceMultiplier
        )
        let growth = store.awardExperience(experience, to: pokemon)
        let evolution = growth == nil ? nil : await evolutions.evolution(for: pokemon)
        return BattleReward(
            pokemon: pokemon,
            species: species,
            experience: experience,
            before: before,
            after: pokemon.progress,
            newMoves: growth?.newMoves ?? [],
            evolution: evolution
        )
    }
}
