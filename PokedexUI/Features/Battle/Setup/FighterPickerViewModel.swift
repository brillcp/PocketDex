import Foundation
import Observation

/// Drives `FighterPickerView`: the player's own Pokémon to send out against
/// a wild one, with what each would bring to the battle, and the loadout
/// screen for the one chosen.
///
/// The view owns the `@Query` of the player's Pokémon (SwiftData pushes
/// store changes to views) and hands each new result to `update(owned:)`.
@MainActor
@Observable
final class FighterPickerViewModel {
    /// A fighter is one of the player's Pokémon.
    typealias Fighter = TeamMember

    private let members: TeamMembers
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
        members: TeamMembers,
        makeSetup: @escaping @MainActor (Fighter) -> BattleSetupViewModel
    ) {
        self.opponent = opponent
        self.members = members
        self.makeSetup = makeSetup
    }
}

// MARK: - Public functions
extension FighterPickerViewModel {
    /// New rows from the view's query.
    func update(owned: [OwnedPokemon]) {
        fighters = members.members(owned)
    }

    /// The loadout screen for `fighter` against the opponent.
    func setupViewModel(for fighter: Fighter) -> BattleSetupViewModel {
        makeSetup(fighter)
    }
}
