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

extension BattleReward {
    /// One fill of the experience bar, at `level`, from `start` to `end`
    /// (0...1 of the way to the next level).
    struct BarFill: Equatable {
        let level: Int
        let start: Double
        let end: Double
    }

    /// The experience bar's fills, as the games show a gain: from where it
    /// was to full at each level gained, starting over at the next level,
    /// then on to where it is now.
    var barFills: [BarFill] {
        guard levelledUp else {
            return [BarFill(level: before.level, start: before.progressToNextLevel, end: after.progressToNextLevel)]
        }
        let first = BarFill(level: before.level, start: before.progressToNextLevel, end: 1)
        let between = ((before.level + 1)..<after.level).map { BarFill(level: $0, start: 0, end: 1) }
        let last = BarFill(level: after.level, start: 0, end: after.progressToNextLevel)
        return [first] + between + [last]
    }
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
