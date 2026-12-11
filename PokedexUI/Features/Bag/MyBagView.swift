import SwiftUI
import SwiftData

/// "My bag" sheet, opened from the My team toolbar: a three-column grid of
/// the items the player carries into every battle, with their counts, and
/// the money. Each count can be raised by buying one or lowered by selling
/// one back (`BagCountControl`). The `@Query` keeps it live, so an item
/// leaves the list (animated) when its last one is sold.
struct MyBagView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BagItem.itemName) private var bag: [BagItem]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: GridLayout.three.layout, spacing: GridLayout.three.spacing) {
                ForEach(bag, id: \.itemName, content: cell)
            }
            .animation(DesignKit.Animation.Primitive.easeInOut25, value: bag.map(\.itemName))
        }
        .font(.pixel14)
        .foregroundStyle(.white)
        .scrollIndicators(.hidden)
        .background {
            if bag.isEmpty {
                Text("myBag.empty")
                    .foregroundStyle(.secondary)
                    .font(.pixel14)
            }
        }
        .applyPokedexStyling(title: MyBag.title, navColor: colorScheme == .light ? .pokedexRed : .darkGrey)
        .toolbar {
            WalletToolbarItem()
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .cancel, action: close)
            }
        }
    }
}

// MARK: - Private
private extension MyBagView {
    func close() {
        dismiss()
    }

    func cell(for entry: BagItem) -> some View {
        BagItemCard(itemName: entry.itemName) {
            BagCountControl(itemName: entry.itemName)
        }
        .transition(.blurReplace)
    }
}
