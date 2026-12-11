import Foundation

// MARK: - Screens
extension ViewModelFactory {
    /// The My team tab, and the screen for each team member it opens.
    @MainActor
    func myTeam() -> MyTeamViewModel {
        MyTeamViewModel(
            members: teamMembers,
            store: owned,
            makeMemberViewModel: teamMember
        )
    }

    @MainActor
    func teamMember(_ member: TeamMember) -> TeamMemberViewModel {
        TeamMemberViewModel(
            member: member,
            store: owned,
            bag: bag,
            healingCenter: HealingCenter(store: owned, wallet: bag, members: teamMembers),
            catalog: container.battleCatalog,
            movePools: movePools
        )
    }

    @MainActor
    func starterPick() -> StarterPickViewModel {
        StarterPickViewModel(store: owned, bag: bag, wallet: bag)
    }
}
