import Foundation
import PokeBattleKit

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
    /// A win can drop an item the opponent was holding: a wild battle, not
    /// one between two devices.
    var dropsItems = false

    /// Awards it; with prize money when `paysMoney` (a win), a roll for a
    /// dropped item when it's a win that drops items, and the opponent
    /// named when `caught`.
    func award(paysMoney: Bool, caught: Bool = false) async -> BattleReward {
        await rewards.award(
            to: fighter,
            of: fighterSpecies,
            forDefeating: opponentSpecies,
            at: opponentLevel,
            paysMoney: paysMoney,
            dropsItem: paysMoney && dropsItems,
            caught: caught
        )
    }
}
