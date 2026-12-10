import SwiftUI

/// Every item in one category, with its effect text, and for each item the
/// shop sells, a button to buy one into "My bag". The money shows in the
/// toolbar.
struct ItemDetailView: View {
    @State var viewModel: ItemDetailViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: DesignKit.Spacing.Primitive.s2) {
                ForEach(viewModel.items, id: \.id, content: itemRow)
            }
        }
        .font(.pixel14)
        .foregroundStyle(.white)
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .applyPokedexStyling(title: viewModel.title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { WalletBadge() }
        }
    }
}

// MARK: - Private
private extension ItemDetailView {
    func itemRow(for item: ItemDetail) -> some View {
        ItemDetailRowView(item: item) {
            BuyButton(itemName: item.name)
        }
    }
}
