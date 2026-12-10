import Foundation
import PokeBattleKit

/// One of the player's Pokémon, as it would enter a battle: its species,
/// its battle stats at its level and the moves it carries. Shown by My team
/// and the fighter picker.
struct TeamMember: Identifiable, Hashable {
    let owned: OwnedPokemon
    /// The species it is now.
    let species: Pokemon
    /// Its battle stats at its level, at full HP, as the battle builds
    /// them.
    let combatant: Combatant
    /// The moves it carries, in order.
    let moves: [Move]

    var id: UUID { owned.id }

    static func == (lhs: TeamMember, rhs: TeamMember) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

/// Builds `TeamMember`s from the player's Pokémon, with the same rules and
/// move catalogue as the battle.
@MainActor
struct TeamMembers {
    let store: any OwnedPokemonStoring
    let catalog: any BattleCatalogReading
    let rules: BattleRules

    /// `pokemon` as a team member, or `nil` if the Pokédex doesn't have its
    /// species.
    func member(_ pokemon: OwnedPokemon) -> TeamMember? {
        guard let species = store.species(id: pokemon.speciesID) else { return nil }
        return TeamMember(
            owned: pokemon,
            species: species,
            combatant: Combatant(pokemon: PokemonViewModel(pokemon: species), moves: [], rules: rules, level: pokemon.level),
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
    /// evolves or changes its carried moves, so a list of them can rebuild
    /// its members.
    struct Changes: Equatable {
        let rows: [String]

        init(_ owned: [OwnedPokemon]) {
            rows = owned.map { "\($0.id)-\($0.speciesID)-\($0.experience)-\($0.carriedMoves)" }
        }
    }
}
