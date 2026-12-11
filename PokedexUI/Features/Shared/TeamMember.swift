import Foundation
import PokeBattleKit

/// One of the player's Pokémon, as it would enter a battle: its species,
/// its battle stats at its level and the moves it carries. Shown by My team
/// and the fighter picker.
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

    /// The same Pokémon as it stands: also its species, level, HP, status
    /// and moves, so SwiftUI redraws a row once any of them changes. An
    /// id-only check kept rows showing the HP and status they had when
    /// first drawn.
    static func == (lhs: TeamMember, rhs: TeamMember) -> Bool {
        lhs.id == rhs.id
            && lhs.species.id == rhs.species.id
            && lhs.combatant.level == rhs.combatant.level
            && lhs.combatant.maxHP == rhs.combatant.maxHP
            && lhs.combatant.currentHP == rhs.combatant.currentHP
            && lhs.combatant.status == rhs.combatant.status
            && lhs.moves.map(\.name) == rhs.moves.map(\.name)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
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

extension TeamMembers {
    /// Changes when one of the player's Pokémon is added, gains experience,
    /// evolves, changes its carried moves, or loses or gets back HP or a
    /// status, so a list of them can rebuild its members.
    struct Changes: Equatable {
        let rows: [String]

        init(_ owned: [OwnedPokemon]) {
            rows = owned.map {
                "\($0.id)-\($0.speciesID)-\($0.experience)-\($0.carriedMoves)-\($0.hpLost)-\($0.statusName)"
            }
        }
    }
}
