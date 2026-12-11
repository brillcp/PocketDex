import SwiftUI

/// Every item in one category, with its effect text.
struct ItemDetailView: View {
    @Environment(\.colorScheme) private var colorScheme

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
        .applyPokedexStyling(title: "\(viewModel.title)", navColor: colorScheme == .light ? .pokedexRed : .darkGrey)
    }
}

// MARK: - Private
private extension ItemDetailView {
    func itemRow(for item: ItemDetail) -> some View {
        ItemDetailRowView(item: item)
    }
}
