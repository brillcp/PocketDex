import Foundation
import Observation
import PokeBattleKit

/// Drives `TeamMemberView`: one of the player's Pokémon with every move it
/// has learned, where the four it carries into battle are picked, items
/// from "My bag" to heal, cure or revive it between battles, and the
/// Healing Center for it alone. A change is saved as soon as it's made.
@MainActor
@Observable
final class TeamMemberViewModel {
    private let store: any OwnedPokemonStoring
    private let bag: any BagStoring
    private let healingCenter: HealingCenter
    private let catalog: BattleCatalog
    private let movePools: MovePoolBuilder

    /// The Pokémon, with its HP and status as they stand.
    private(set) var member: TeamMember
    let selection = MoveSelection(loadoutSize: OwnedPokemon.maxCarriedMoves)

    init(
        member: TeamMember,
        store: any OwnedPokemonStoring,
        bag: any BagStoring,
        healingCenter: HealingCenter,
        catalog: BattleCatalog,
        movePools: MovePoolBuilder
    ) {
        self.member = member
        self.store = store
        self.bag = bag
        self.healingCenter = healingCenter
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

    /// Whether anything in "My bag" would help it now: a heal or a cure
    /// while it stands, a revive once it has fainted.
    var hasUsableItems: Bool {
        bag.battleBag().items.contains(where: canUse)
    }

    /// Whether `item` would help it now.
    func canUse(_ item: BattleItem) -> Bool {
        item.canUseOutsideBattle(on: member.combatant)
    }

    /// Whether it has lost HP, has a status or has fainted.
    var needsHealing: Bool {
        PokemonCondition(of: member.combatant).needsHealing
    }

    /// What healing it at the Healing Center costs: the fee if it has
    /// fainted, otherwise nothing.
    var healingCost: Int {
        healingCenter.cost(of: member)
    }

    /// Whether the money covers healing it.
    var canHeal: Bool {
        healingCenter.canHeal(member)
    }

    /// Heals it to full HP with no status, at the Healing Center's price.
    /// Does nothing when the money falls short.
    func heal() {
        guard healingCenter.heal(member) else { return }
        member = member.with(PokemonCondition.healthy.applied(to: member.combatant))
    }

    /// Uses one `item` from "My bag" on it and keeps the result. Does
    /// nothing if the item wouldn't help or the bag has none.
    func use(_ item: BattleItem) {
        var combatant = member.combatant
        guard bag.count(of: item.name) > 0, item.useOutsideBattle(on: &combatant) else { return }
        bag.remove(item.name)
        store.keepCondition(of: member.owned, from: combatant)
        member = member.with(combatant)
    }
}
