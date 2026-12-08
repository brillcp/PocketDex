import SwiftUI
import SwiftData
import PokeBattleKit

/// The player's bag during a battle, as a three-column grid: every item in
/// "My bag", with what's left of it this battle. Only items PokeBattleKit supports can be used,
/// and only while they'd do something for `combatant`; the rest are
/// disabled.
struct BattleBagSheet: View {
    @Query(sort: \BagItem.itemName) private var savedBag: [BagItem]

    /// The battle's copy of the bag: the usable items and how many are left.
    let bag: BattleBag
    /// Items that may still be used this battle; `nil` with no limit.
    let usesLeft: Int?
    let combatant: Combatant
    let onUse: (BattleItem) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                if let usesLeft {
                    Text("battle.bag.usesLeft \(usesLeft)")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(DesignKit.Spacing.Primitive.s16)
                }
                LazyVGrid(columns: GridLayout.three.layout, spacing: GridLayout.three.spacing) {
                    ForEach(itemNames, id: \.self, content: cell)
                }
            }
            .font(.pixel14)
            .foregroundStyle(.white)
            .scrollIndicators(.hidden)
            .applyPokedexStyling(title: MyBag.title, navColor: .darkGrey)
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Private
private extension BattleBagSheet {
    /// Everything in "My bag", plus anything left in the battle's copy.
    var itemNames: [String] {
        Set(savedBag.map(\.itemName)).union(bag.itemNames).sorted()
    }

    func cell(for itemName: String) -> some View {
        let item = BattleItem.named(itemName)
        let count = item == nil ? savedCount(of: itemName) : bag.count(of: itemName)
        let isUsable = item.map { bag.count(of: $0.name) > 0 && $0.hasEffect(on: combatant) } ?? false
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
    }

    func savedCount(of itemName: String) -> Int {
        savedBag.first { $0.itemName == itemName }?.quantity ?? 0
    }
}
