import SwiftUI
import SwiftData

/// "My bag" sheet, opened from the My team toolbar: a three-column grid of
/// the items the player carries into every battle, with their counts, and
/// the money. The Market, for buying and selling, opens from here as a
/// sheet.
/// The `@Query` keeps it live, so an item leaves the list (animated) when
/// its last one is sold.
struct MyBagView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.viewModels) private var viewModels
    @Query(sort: \BagItem.itemName) private var bag: [BagItem]
    @State private var showsMarket = false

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
            ToolbarItem(placement: .topBarTrailing) {
                Button(Market.title, systemImage: Market.icon, action: showMarket)
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .cancel, action: close)
            }
        }
        .sheet(isPresented: $showsMarket) {
            NavigationStack {
                MarketView(viewModel: viewModels.market())
            }
            .presentationDetents([.large])
        }
    }
}

// MARK: - Private
private extension MyBagView {
    func close() {
        dismiss()
    }

    func showMarket() {
        showsMarket = true
    }

    func cell(for entry: BagItem) -> some View {
        BagItemCard(itemName: entry.itemName) {
            Text("battle.bag.count \(entry.quantity)")
                .font(.pixel12)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(entry.quantity)))
        }
        .transition(.blurReplace)
    }
}
