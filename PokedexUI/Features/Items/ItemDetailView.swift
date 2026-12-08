import SwiftUI

/// Every item in one category, with its effect text and a button to add
/// it to "My bag".
struct ItemDetailView<ViewModel: ItemDetailViewModelProtocol>: View {
    @State var viewModel: ViewModel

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
    }
}

// MARK: - Private
private extension ItemDetailView {
    func itemRow(for item: ItemDetail) -> some View {
        ItemDetailRowView(item: item) {
            AddToBagButton(itemName: item.name)
        }
    }
}
