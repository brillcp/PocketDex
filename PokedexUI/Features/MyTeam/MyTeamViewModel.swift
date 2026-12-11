import Foundation
import Observation

/// Drives `MyTeamView`: every Pokémon the player owns, as team members,
/// healing them all at the Pokémon Center, and releasing one, after the
/// player confirms. The last one can't be
/// released, so there's always one to battle with.
///
/// The view owns the `@Query` of the player's Pokémon (SwiftData pushes
/// store changes to views) and hands each new result to `update(owned:)`.
@MainActor
@Observable
final class MyTeamViewModel {
    private let members: TeamMembers
    private let store: any OwnedPokemonStoring
    private let makeMemberViewModel: @MainActor (TeamMember) -> TeamMemberViewModel

    /// The player's Pokémon whose species the Pokédex has, in the order
    /// given.
    private(set) var team: [TeamMember] = []
    /// The opened team member; drives the push to its moves.
    var selected: TeamMember?
    /// The team member waiting for the player to confirm its release.
    var releasing: TeamMember?

    /// `makeMemberViewModel` builds the screen for an opened team member
    /// (see `ViewModelFactory`).
    init(
        members: TeamMembers,
        store: any OwnedPokemonStoring,
        makeMemberViewModel: @escaping @MainActor (TeamMember) -> TeamMemberViewModel
    ) {
        self.members = members
        self.store = store
        self.makeMemberViewModel = makeMemberViewModel
    }
}

// MARK: - Public functions
extension MyTeamViewModel {
    /// New rows from the view's query.
    func update(owned: [OwnedPokemon]) {
        team = members.members(owned)
    }

    /// Whether any team member has lost HP, has a status or has fainted.
    var needsHealing: Bool {
        team.contains { $0.owned.needsHealing }
    }

    /// Heals every team member to full HP with no status, fainted ones
    /// too, as at a Pokémon Center. The view's query then rebuilds the
    /// rows.
    func healAll() {
        store.healAll()
    }

    /// Whether a team member can be released: not the last one.
    var canRelease: Bool { team.count > 1 }

    /// Asks the player to confirm releasing `member`.
    func askToRelease(_ member: TeamMember) {
        guard canRelease else { return }
        releasing = member
    }

    /// Releases `member`, once confirmed. The view's query then drops its
    /// row.
    func release(_ member: TeamMember) {
        releasing = nil
        guard canRelease else { return }
        if selected?.id == member.id { selected = nil }
        store.release(member.owned)
    }

    /// The screen for `member`.
    func memberViewModel(for member: TeamMember) -> TeamMemberViewModel {
        makeMemberViewModel(member)
    }
}
