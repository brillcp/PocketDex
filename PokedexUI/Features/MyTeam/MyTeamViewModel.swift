import Foundation
import Observation

/// Drives `MyTeamView`: every Pokémon the player owns, as team members.
///
/// The view owns the `@Query` of the player's Pokémon (SwiftData pushes
/// store changes to views) and hands each new result to `update(owned:)`.
@MainActor
@Observable
final class MyTeamViewModel {
    private let members: TeamMembers
    private let makeMemberViewModel: @MainActor (TeamMember) -> TeamMemberViewModel

    /// The player's Pokémon whose species the Pokédex has, in the order
    /// given.
    private(set) var team: [TeamMember] = []
    /// The opened team member; drives the push to its moves.
    var selected: TeamMember?

    /// `makeMemberViewModel` builds the screen for an opened team member
    /// (see `ViewModelFactory`).
    init(members: TeamMembers, makeMemberViewModel: @escaping @MainActor (TeamMember) -> TeamMemberViewModel) {
        self.members = members
        self.makeMemberViewModel = makeMemberViewModel
    }
}

// MARK: - Public functions
extension MyTeamViewModel {
    /// New rows from the view's query.
    func update(owned: [OwnedPokemon]) {
        team = members.members(owned)
    }

    /// The screen for `member`.
    func memberViewModel(for member: TeamMember) -> TeamMemberViewModel {
        makeMemberViewModel(member)
    }
}
