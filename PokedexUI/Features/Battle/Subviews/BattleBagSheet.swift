import SwiftUI
import PokeBattleKit

/// The player's bag during a battle (`BagSheet`): every item in "My bag",
/// with what's left of it this battle. Only items PokeBattleKit supports
/// can be used, and only while they'd do something
/// (`BattleState.canUse(_:by:)`): a heal when hurt, a cure for the current
/// status, a Poké Ball against a wild opponent. The rest are disabled.
struct BattleBagSheet: View {
    /// The battle as it stands: the battle's copy of the bag, item uses
    /// left, and who an item would act on.
    let state: BattleState
    let onUse: (BattleItem) -> Void

    var body: some View {
        BagSheet(
            extraItemNames: state.playerBag.itemNames,
            usesLeft: state.itemUsesLeft(for: .player),
            count: battleCount,
            isUsable: isUsable,
            onUse: onUse
        )
    }
}

// MARK: - Private
private extension BattleBagSheet {
    /// What's left this battle of an item the battle supports; the saved
    /// count for any other.
    func battleCount(of itemName: String) -> Int? {
        BattleItem.named(itemName) == nil ? nil : state.playerBag.count(of: itemName)
    }

    func isUsable(_ item: BattleItem) -> Bool {
        state.canUse(item, by: .player)
    }
}
