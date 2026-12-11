import Foundation

/// The Healing Center, from each Pokémon's page: lost HP and statuses heal
/// for free, and a fainted Pokémon costs `revivalFee` to bring back, half
/// a Revive.
///
/// When every Pokémon the player owns has fainted and the money can't
/// cover the fee, reviving is free, so the player can always battle to earn
/// more.
@MainActor
struct HealingCenter {
    /// What reviving one fainted Pokémon costs: half a Revive's $2,000.
    static let revivalFee = 1_000

    let store: any OwnedPokemonStoring
    let wallet: any WalletStoring
    /// The player's Pokémon as team members, to tell which have fainted.
    let members: TeamMembers

    /// What healing `member` costs: the fee if it has fainted, unless the
    /// player is stranded.
    func cost(of member: TeamMember) -> Int {
        guard member.isFainted, !isStranded else { return 0 }
        return Self.revivalFee
    }

    /// Whether the money covers healing `member` alone.
    func canHeal(_ member: TeamMember) -> Bool {
        wallet.money >= cost(of: member)
    }

    /// Heals `member` alone, paying its fee. Returns whether it did: not
    /// when the money falls short.
    @discardableResult
    func heal(_ member: TeamMember) -> Bool {
        let fee = cost(of: member)
        guard fee == 0 || wallet.spend(fee) else { return false }
        store.heal([member.owned])
        return true
    }
}

// MARK: - Private
private extension HealingCenter {
    /// Every Pokémon the player owns has fainted, and the money can't
    /// revive one.
    var isStranded: Bool {
        wallet.money < Self.revivalFee && members.members(store.ownedPokemon()).allSatisfy(\.isFainted)
    }
}
