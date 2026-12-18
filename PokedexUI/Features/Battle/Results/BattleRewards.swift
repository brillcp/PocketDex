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

/// A wild Pokémon caught in a battle: its species and level.
struct CaughtPokemon {
    let species: Pokemon
    let level: Int
}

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
