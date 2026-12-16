import SwiftUI
import SwiftData
import PokeBattleKit

/// "My bag" as a sheet to use an item from, as a three-column grid: every
/// item in the saved bag with its count. Only items PokeBattleKit supports
/// can be used, and only those `isUsable` allows; the rest are disabled.
/// In a battle (`BattleBagSheet`) or between battles, on one Pokémon.
/// An item for one move (an Ether) first asks which of `pokemon`'s moves
/// missing PP it's for.
///
/// The sheet is as tall as its navigation bar and about three rows of the
/// grid; more items scroll.
struct BagSheet: View {
    @Query(sort: \BagItem.itemName) private var savedBag: [BagItem]
    /// The navigation bar's height, measured from the grid's top inset.
    @State private var barHeight: CGFloat = 56
    /// Measured from the cells; starts at a `BagItemCard`'s usual height.
    @State private var cellHeight: CGFloat = 132
    /// The item for one move being used, while its move is picked.
    @State private var pickingMoveFor: BattleItem?

    /// Items to list besides the saved bag's, such as a battle's own copy.
    var extraItemNames: [String] = []
    /// How many of an item there are; `nil` for the saved bag's count.
    var count: (String) -> Int? = { _ in nil }
    /// Opens the Market, from a toolbar button; no button without it.
    var onOpenMarket: (() -> Void)? = nil
    /// The Pokémon an item is used on, for the moves an Ether can pick.
    let pokemon: Combatant
    let isUsable: (BattleItem) -> Bool
    /// The item, and the move it's for when it's for one.
    let onUse: (BattleItem, String?) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: GridLayout.three.layout, spacing: GridLayout.three.spacing) {
                    ForEach(itemNames, id: \.self, content: cell)
                }
            }
            .scrollIndicators(.hidden)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.safeAreaInsets.top
            } action: { height in
                barHeight = height
            }
            .applyPokedexStyling(title: MyBag.title, navColor: .darkGrey)
            .confirmationDialog("myBag.pickMove", isPresented: isPickingMove, titleVisibility: .visible, presenting: pickingMoveFor) { item in
                ForEach(pokemon.movesMissingPP, id: \.name) { move in
                    Button("myBag.pickMove.move \(move.displayName) \(pokemon.ppLeft(for: move) ?? 0) \(move.pp ?? 0)") {
                        onUse(item, move.name)
                    }
                }
            }
            .toolbar {
                if let onOpenMarket {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(Market.title, systemImage: Market.icon, action: onOpenMarket)
                    }
                }
            }
        }
        .font(.pixel16)
        .foregroundStyle(.white)
        .presentationDetents([.height(sheetHeight)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.darkGrey)
    }
}

// MARK: - Private
private extension BagSheet {
    /// The navigation bar plus the grid rows, and a little room at the
    /// bottom.
    var sheetHeight: CGFloat {
        barHeight + cellHeight * 3 + GridLayout.three.spacing + DesignKit.Spacing.Primitive.s16
    }

    var itemNames: [String] {
        Set(savedBag.map(\.itemName)).union(extraItemNames).sorted()
    }

    func cell(for itemName: String) -> some View {
        let item = BattleItem.named(itemName)
        let amount = count(itemName) ?? savedCount(of: itemName)
        let canUse = amount > 0 && (item.map(isUsable) ?? false)
        return Button {
            guard let item else { return }
            if item.targetsMove {
                pickingMoveFor = item
            } else {
                onUse(item, nil)
            }
        } label: {
            BagItemCard(itemName: itemName) {
                Text("battle.bag.count \(amount)")
                    .font(.pixel12)
                    .monospacedDigit()
            }
        }
        .buttonStyle(.plain)
        .disabled(!canUse)
        .opacity(canUse ? 1 : Opacity.disabled)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            cellHeight = height
        }
    }

    var isPickingMove: Binding<Bool> {
        Binding {
            pickingMoveFor != nil
        } set: { isPresented in
            if !isPresented { pickingMoveFor = nil }
        }
    }

    func savedCount(of itemName: String) -> Int {
        savedBag.first { $0.itemName == itemName }?.quantity ?? 0
    }
}
