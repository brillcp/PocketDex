import SwiftUI
import SwiftData
import PokeBattleKit

/// "My bag" as a sheet to use an item from, as a three-column grid: every
/// item in the saved bag with its count. Only items PokeBattleKit supports
/// can be used, and only those `isUsable` allows; the rest are disabled.
/// In a battle (`BattleBagSheet`) or between battles, on one Pokémon.
///
/// The sheet is as tall as about three rows of the grid; more items
/// scroll.
struct BagSheet: View {
    @Query(sort: \BagItem.itemName) private var savedBag: [BagItem]
    @State private var headerHeight: CGFloat = 0
    /// Measured from the cells; starts at a `BagItemCard`'s usual height.
    @State private var cellHeight: CGFloat = 132

    /// Items to list besides the saved bag's, such as a battle's own copy.
    var extraItemNames: [String] = []
    /// What's left of the item limit, shown in the header; `nil` without
    /// one.
    var usesLeft: Int? = nil
    /// How many of an item there are; `nil` for the saved bag's count.
    var count: (String) -> Int? = { _ in nil }
    let isUsable: (BattleItem) -> Bool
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
private extension BagSheet {
    /// The header plus the grid rows, and a little room at the bottom.
    var sheetHeight: CGFloat {
        headerHeight + cellHeight * 3 + GridLayout.three.spacing + DesignKit.Spacing.Primitive.s16
    }

    var header: some View {
        HStack {
            Label(MyBag.title, systemImage: MyBag.icon)
            Spacer()
            if let usesLeft {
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

    var itemNames: [String] {
        Set(savedBag.map(\.itemName)).union(extraItemNames).sorted()
    }

    func cell(for itemName: String) -> some View {
        let item = BattleItem.named(itemName)
        let amount = count(itemName) ?? savedCount(of: itemName)
        let canUse = amount > 0 && (item.map(isUsable) ?? false)
        return Button {
            if let item { onUse(item) }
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

    func savedCount(of itemName: String) -> Int {
        savedBag.first { $0.itemName == itemName }?.quantity ?? 0
    }
}
