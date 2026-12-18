import Foundation
import PokeBattleKit

/// Gives the player what a battle earned: experience for the Pokémon that
/// fought (the Gen V formula times ``experienceMultiplier``, saved through
/// the store, which teaches it the moves it reaches on the way), for a
/// win PokeBattleKit's `PrizeMoney` into the wallet, and for a wild win
/// maybe an item into "My bag" (PokeBattleKit's `Loot`: one it was holding
/// in the games, or a quarter of the time one for its level and types). A
/// loss gives nothing.
@MainActor
struct BattleRewards {
    /// How much faster than the games Pokémon level up. Tuned in play.
    static let experienceMultiplier = 2.0

    let store: any OwnedPokemonStoring
    let wallet: any WalletStoring
    /// "My bag", for a dropped item.
    let bag: any BagStoring
    let evolutions: any EvolutionChecking
    /// Picks the item a beaten wild Pokémon drops, if any, from its species
    /// and level: PokeBattleKit's `Loot` roll, or a fixed pick in tests.
    var rollDrop: @MainActor (_ species: Pokemon, _ level: Int) -> String? = { species, level in
        Loot.roll(
            heldItems: species.heldItems,
            level: level,
            types: species.types.map(\.type.name),
            isLegendary: species.isLegendary || species.isMythical
        )
    }

    /// Awards `pokemon`, of species `species`, the experience for beating
    /// or catching `defeated` at `level`, the prize money too when
    /// `paysMoney` (a win), and a roll for an item `defeated` was holding
    /// when `dropsItem` (a wild win). When `caught`, the reward names it.
    func award(
        to pokemon: OwnedPokemon,
        of species: Pokemon,
        forDefeating defeated: Pokemon,
        at level: Int,
        paysMoney: Bool,
        dropsItem: Bool = false,
        caught: Bool = false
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
        let drop = dropsItem ? rollDrop(defeated, level) : nil
        if let drop {
            bag.add(drop, count: 1)
        }
        let evolution = growth == nil ? nil : await evolutions.evolution(for: pokemon)
        return BattleReward(
            pokemon: pokemon,
            species: species,
            experience: experience,
            before: before,
            after: pokemon.progress,
            newMoves: growth?.newMoves ?? [],
            evolution: evolution,
            money: money,
            drop: drop,
            caught: caught ? CaughtPokemon(species: defeated, level: level) : nil
        )
    }
}
