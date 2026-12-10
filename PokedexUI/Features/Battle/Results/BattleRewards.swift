import Foundation
import PokeBattleKit

/// What the player got from one battle won or drawn, or a catch: the
/// experience its Pokémon gained, and the prize money for a win.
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
    /// Prize money, for a win; 0 for a draw or a catch.
    let money: Int

    var levelledUp: Bool { after.level > before.level }
}

/// Gives the player what a battle earned: experience for the Pokémon that
/// fought (the Gen V formula times ``experienceMultiplier``, saved through
/// the store, which teaches it the moves it reaches on the way), and for a
/// win, PokeBattleKit's `PrizeMoney` into the wallet. A loss gives
/// nothing.
@MainActor
struct BattleRewards {
    /// How much faster than the games Pokémon level up. Tuned in play.
    static let experienceMultiplier = 2.0

    let store: any OwnedPokemonStoring
    let wallet: any WalletStoring
    let evolutions: any EvolutionChecking

    /// Awards `pokemon`, of species `species`, the experience for beating
    /// or catching `defeated` at `level`, and the prize money too when
    /// `paysMoney` (a win).
    func award(
        to pokemon: OwnedPokemon,
        of species: Pokemon,
        forDefeating defeated: Pokemon,
        at level: Int,
        paysMoney: Bool
    ) async -> BattleReward {
        let before = pokemon.progress
        let experience = Experience.gained(
            baseExperience: defeated.baseExperience,
            level: level,
            winnerLevel: pokemon.level,
            multiplier: Self.experienceMultiplier
        )
        let growth = store.awardExperience(experience, to: pokemon)
        let money = paysMoney ? PrizeMoney.forWin(over: level) : 0
        wallet.earn(money)
        let evolution = growth == nil ? nil : await evolutions.evolution(for: pokemon)
        return BattleReward(
            pokemon: pokemon,
            species: species,
            experience: experience,
            before: before,
            after: pokemon.progress,
            newMoves: growth?.newMoves ?? [],
            evolution: evolution,
            money: money
        )
    }
}

/// What a battle can give the player: who gains the experience, and the
/// species and level it's up against.
@MainActor
struct BattlePrize {
    let fighter: OwnedPokemon
    let fighterSpecies: Pokemon
    let opponentSpecies: Pokemon
    /// The opponent's own level, which may differ from the level it
    /// battled at (between devices, every Pokémon battles at 50).
    let opponentLevel: Int
    let rewards: BattleRewards

    /// Awards it; with prize money when `paysMoney` (a win).
    func award(paysMoney: Bool) async -> BattleReward {
        await rewards.award(
            to: fighter, of: fighterSpecies, forDefeating: opponentSpecies, at: opponentLevel, paysMoney: paysMoney
        )
    }
}
