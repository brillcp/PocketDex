import Foundation

/// The Healing Center's prices: lost HP and statuses heal for free, and
/// each fainted Pokémon costs `revivalFee` to bring back, half a Revive.
///
/// With too little money it revives as many as the money covers, in team
/// order. When that leaves none able to battle, it revives the first
/// fainted one for free, so the player can always battle to earn more.
@MainActor
struct HealingCenter {
    /// What reviving one fainted Pokémon costs: half a Revive's $2,000.
    static let revivalFee = 1_000

    let store: any OwnedPokemonStoring
    let wallet: any WalletStoring

    /// What healing all of `team` costs: the fee for each fainted one.
    func cost(of team: [TeamMember]) -> Int {
        team.count(where: \.isFainted) * Self.revivalFee
    }

    /// Heals `team`: everyone standing for free, and as many fainted ones
    /// as the money covers. Returns the money spent.
    @discardableResult
    func heal(_ team: [TeamMember]) -> Int {
        let standing = team.filter { !$0.isFainted }
        let fainted = team.filter(\.isFainted)
        var revived = Array(fainted.prefix(wallet.money / Self.revivalFee))
        let fee = revived.count * Self.revivalFee
        guard fee == 0 || wallet.spend(fee) else { return 0 }
        if standing.isEmpty, revived.isEmpty, let first = fainted.first {
            revived = [first]
        }
        store.heal((standing + revived).map(\.owned))
        return fee
    }
}
