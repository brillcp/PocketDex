import Foundation
import Observation
import PokeBattleKit

/// Drives `FighterPickerView`: the player's own Pokémon to send out against
/// a wild one, with what each would bring to the battle, and the loadout
/// screen for the one chosen.
///
/// The view owns the `@Query` of the player's Pokémon (SwiftData pushes
/// store changes to views) and hands each new result to `update(owned:)`.
@MainActor
@Observable
final class FighterPickerViewModel {
    /// One of the player's Pokémon, as it would enter a battle.
    struct Fighter: Identifiable, Hashable {
        let owned: OwnedPokemon
        /// The species it is now.
        let species: Pokemon
        /// Its battle stats at its level, at full HP, as the battle builds
        /// them.
        let combatant: Combatant
        /// The moves it carries, in order.
        let moves: [Move]

        var id: UUID { owned.id }

        static func == (lhs: Fighter, rhs: Fighter) -> Bool {
            lhs.id == rhs.id
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(id)
        }
    }

    private let store: any OwnedPokemonStoring
    private let catalog: any BattleCatalogReading
    private let rules: BattleRules
    private let makeSetup: @MainActor (Fighter) -> BattleSetupViewModel

    /// The wild Pokémon being challenged.
    let opponent: Pokemon
    /// The player's Pokémon whose species the Pokédex has, in the order
    /// given.
    private(set) var fighters: [Fighter] = []
    /// The chosen fighter; drives the push to the loadout screen.
    var chosen: Fighter?

    /// `makeSetup` builds the loadout screen's view model for a chosen
    /// fighter against `opponent` (see `ViewModelFactory`).
    init(
        opponent: Pokemon,
        store: any OwnedPokemonStoring,
        catalog: any BattleCatalogReading,
        rules: BattleRules,
        makeSetup: @escaping @MainActor (Fighter) -> BattleSetupViewModel
    ) {
        self.opponent = opponent
        self.store = store
        self.catalog = catalog
        self.rules = rules
        self.makeSetup = makeSetup
    }
}

// MARK: - Public functions
extension FighterPickerViewModel {
    /// New rows from the view's query.
    func update(owned: [OwnedPokemon]) {
        fighters = owned.compactMap(fighter)
    }

    /// The loadout screen for `fighter` against the opponent.
    func setupViewModel(for fighter: Fighter) -> BattleSetupViewModel {
        makeSetup(fighter)
    }
}

// MARK: - Private functions
private extension FighterPickerViewModel {
    func fighter(_ pokemon: OwnedPokemon) -> Fighter? {
        guard let species = store.species(id: pokemon.speciesID) else { return nil }
        return Fighter(
            owned: pokemon,
            species: species,
            combatant: Combatant(pokemon: PokemonViewModel(pokemon: species), moves: [], rules: rules, level: pokemon.level),
            moves: pokemon.carriedMoves.compactMap { catalog.move(named: $0) }
        )
    }
}
