import Foundation
import PokeBattleKit

/// One of the player's Pokémon, as it would enter a battle: its species,
/// its battle stats at its level and the moves it carries. Shown by My team
/// and the fighter picker.
///
/// A value snapshot: two compare equal only when everything in them does,
/// so a row redraws as soon as any of it changes.
struct TeamMember: Identifiable, Hashable {
    let owned: OwnedPokemon
    /// The species it is now.
    let species: Pokemon
    /// Its battle stats at its level, as the battle builds them, with the
    /// HP and status it kept from its last battle.
    let combatant: Combatant
    /// The moves it carries, in order.
    let moves: [Move]

    var id: UUID { owned.id }

    /// It has fainted and can't battle until it's revived or healed.
    var isFainted: Bool { combatant.isFainted }

    /// The same member with `combatant`'s HP and status, after an item.
    func with(_ combatant: Combatant) -> TeamMember {
        TeamMember(owned: owned, species: species, combatant: combatant, moves: moves)
    }
}

/// Builds `TeamMember`s from the player's Pokémon, with the same rules and
/// move catalogue as the battle.
@MainActor
struct TeamMembers {
    let species: any SpeciesLookup
    let catalog: any BattleCatalogReading
    let rules: BattleRules

    /// `pokemon` as a team member, or `nil` if the Pokédex doesn't have its
    /// species.
    func member(_ pokemon: OwnedPokemon) -> TeamMember? {
        guard let species = species.species(id: pokemon.speciesID) else { return nil }
        return TeamMember(
            owned: pokemon,
            species: species,
            combatant: pokemon.withCondition(
                Combatant(pokemon: PokemonViewModel(pokemon: species), moves: [], rules: rules, level: pokemon.level)
            ),
            moves: pokemon.carriedMoves.compactMap { catalog.move(named: $0) }
        )
    }

    /// The team members among `owned`, in the order given.
    func members(_ owned: [OwnedPokemon]) -> [TeamMember] {
        owned.compactMap(member)
    }
}
