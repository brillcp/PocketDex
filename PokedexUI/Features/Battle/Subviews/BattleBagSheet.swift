import SwiftUI
import PokeBattleKit

/// The player's bag during a battle (`BagSheet`): every item in "My bag",
/// with what's left of it this battle. Only items PokeBattleKit supports
/// can be used, and only while they'd do something
/// (`BattleState.canUse(_:by:)`): a heal when hurt, a cure for the current
/// status, a Poké Ball against a wild opponent. The rest are disabled.
///
/// In a wild battle the Market opens from it; what's bought there can be
/// used in this battle.
struct BattleBagSheet: View {
    @Environment(\.viewModels) private var viewModels
    @State private var market: MarketViewModel?

    /// The battle as it stands: the battle's copy of the bag, item uses
    /// left, and who an item would act on.
    let state: BattleState
    /// Takes the battle's bag from "My bag" again once the Market closes;
    /// `nil` where the Market can't open (a battle between two devices).
    var onRestock: (() -> Void)? = nil
    /// The item, and the move it's for when it's for one (an Ether).
    let onUse: (BattleItem, String?) -> Void

    var body: some View {
        BagSheet(
            extraItemNames: state.playerBag.itemNames,
            count: battleCount,
            onOpenMarket: onOpenMarket,
            pokemon: state.player,
            isUsable: isUsable,
            onUse: onUse
        )
        .sheet(item: $market, onDismiss: onRestock) { market in
            NavigationStack {
                MarketView(viewModel: market)
            }
            .presentationDetents([.large])
        }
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

    /// Only where the battle takes in what's bought (`onRestock`).
    var onOpenMarket: (() -> Void)? {
        guard onRestock != nil else { return nil }
        return openMarket
    }

    func openMarket() {
        market = viewModels.market()
    }
}
