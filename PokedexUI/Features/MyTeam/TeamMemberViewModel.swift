import Foundation
import Observation
import PokeBattleKit

/// Drives `TeamMemberView`: one of the player's Pokémon with every move it
/// has learned, where the four it carries into battle are picked. A change
/// is saved as soon as it's made.
@MainActor
@Observable
final class TeamMemberViewModel {
    private let store: any OwnedPokemonStoring
    private let catalog: BattleCatalog
    private let movePools: MovePoolBuilder

    let member: TeamMember
    let selection = MoveSelection(loadoutSize: OwnedPokemon.maxCarriedMoves)

    init(member: TeamMember, store: any OwnedPokemonStoring, catalog: BattleCatalog, movePools: MovePoolBuilder) {
        self.member = member
        self.store = store
        self.catalog = catalog
        self.movePools = movePools
    }
}

// MARK: - Public functions
extension TeamMemberViewModel {
    /// Every learned move, strongest first, with the carried ones selected
    /// at the top. Waits for the move catalogue if it's still loading.
    func prepare() async {
        try? await catalog.load()
        let learned = movePools.moves(named: member.owned.learnedMoves)
        selection.load(ranked: learned)
        selection.recommend(member.owned.carriedMoves.compactMap { name in learned.first { $0.name == name } })
    }

    /// Saves the picked moves as the ones it carries.
    func carrySelection() {
        store.setCarriedMoves(selection.selectedMoves.map(\.name), for: member.owned)
    }
}
