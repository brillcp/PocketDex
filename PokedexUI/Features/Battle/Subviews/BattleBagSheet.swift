import SwiftUI
import SwiftData
import PokeBattleKit

/// The player's bag during a battle, as a three-column grid: every item in
/// "My bag", with what's left of it this battle. Only items PokeBattleKit
/// supports can be used, and only while they'd do something
/// (`BattleState.canUse(_:by:)`): a heal when hurt, a cure for the current
/// status, a Poké Ball against a wild opponent. The rest are disabled.
///
/// The sheet is as tall as two rows of the grid; more items scroll.
struct BattleBagSheet: View {
    @Query(sort: \BagItem.itemName) private var savedBag: [BagItem]
    @State private var headerHeight: CGFloat = 0
    /// Measured from the cells; starts at a `BagItemCard`'s usual height.
    @State private var cellHeight: CGFloat = 124

    /// The battle as it stands: the battle's copy of the bag, item uses
    /// left, and who an item would act on.
    let state: BattleState
    let onUse: (BattleItem) -> Void

    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s0) {
            header
            ScrollView {
                LazyVGrid(columns: GridLayout.three.layout, spacing: GridLayout.three.spacing) {
                    ForEach(itemNames, id: \.self, content: cell)
                }
            }
            .scrollIndicators(.hidden)
        }
        .font(.pixel16)
        .foregroundStyle(.white)
        .presentationDetents([.height(sheetHeight)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.darkGrey)
    }
}

// MARK: - Private
private extension BattleBagSheet {
    /// The header plus two grid rows, and a little room at the bottom.
    var sheetHeight: CGFloat {
        headerHeight + cellHeight * 2 + GridLayout.three.spacing + DesignKit.Spacing.Primitive.s16
    }

    var header: some View {
        HStack {
            Label(MyBag.title, systemImage: MyBag.icon)
            Spacer()
            if let usesLeft = state.itemUsesLeft(for: .player) {
                Text("battle.bag.usesLeft \(usesLeft)")
                    .foregroundStyle(.secondary)
                    .font(.pixel12)
            }
        }
        .padding(.horizontal, DesignKit.Spacing.Primitive.s16)
        .padding(.top, DesignKit.Spacing.Primitive.s24)
        .padding(.bottom, DesignKit.Spacing.Primitive.s16)
        .background(Color.pokedexRed)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            headerHeight = height
        }
    }

    /// Everything in "My bag", plus anything left in the battle's copy.
    var itemNames: [String] {
        Set(savedBag.map(\.itemName)).union(state.playerBag.itemNames).sorted()
    }

    func cell(for itemName: String) -> some View {
        let item = BattleItem.named(itemName)
        let count = item == nil ? savedCount(of: itemName) : state.playerBag.count(of: itemName)
        let isUsable = item.map { state.canUse($0, by: .player) } ?? false
        return Button {
            if let item { onUse(item) }
        } label: {
            BagItemCard(itemName: itemName) {
                Text("battle.bag.count \(count)")
                    .font(.pixel12)
                    .monospacedDigit()
            }
        }
        .buttonStyle(.plain)
        .disabled(!isUsable)
        .opacity(isUsable ? 1 : Opacity.disabled)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            cellHeight = height
        }
    }

    func savedCount(of itemName: String) -> Int {
        savedBag.first { $0.itemName == itemName }?.quantity ?? 0
    }
}
