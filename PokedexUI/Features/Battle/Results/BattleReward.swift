import Foundation
import PokeBattleKit

/// What the player got from one battle won or drawn, or a catch: the
/// experience its Pokémon gained, and for a win the prize money and, from
/// a wild Pokémon, any item it dropped.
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
    /// The item a beaten wild Pokémon dropped into "My bag", if any.
    var drop: String? = nil
    /// The wild Pokémon caught, for a catch.
    var caught: CaughtPokemon? = nil

    var levelledUp: Bool { after.level > before.level }
}
