import SwiftUI
import SwiftData

/// Items tab listing PokeAPI item categories; tapping one pushes its items,
/// where the ones the shop sells can be bought. The money shows in the
/// toolbar.
/// Shows a spinner behind the (empty) list while the first import runs.
struct ItemListView: View {
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedItem: ItemData?

    @State var viewModel: ItemListViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: DesignKit.Spacing.Primitive.s2) {
                    ForEach(viewModel.items, id: \.title, content: itemRow)
                }
            }
            .font(.pixel14)
            .foregroundStyle(.white)
            .scrollIndicators(.hidden)
            .background {
                if viewModel.isLoading {
                    PixelSpinner(text: "items.loading")
                } else if viewModel.loadFailed, viewModel.items.isEmpty {
                    LoadFailedView(title: "items.loadFailed.title") {
                        Task { await viewModel.loadItems() }
                    }
                }
            }
            .task { await viewModel.loadItems() }
            .applyPokedexStyling(title: Tabs.items.title, navColor: colorScheme == .light ? .pokedexRed : .darkGrey)
            .toolbar {
                WalletToolbarItem()
            }
            .navigationDestination(item: $selectedItem) { item in
                ItemDetailView(viewModel: ItemDetailViewModel(item: item))
            }
        }
    }
}

// MARK: - Private
private extension ItemListView {
    func itemRow(for item: ItemData) -> some View {
        Button {
            selectedItem = item
        } label: {
            ItemRowView(item: item)
        }
        .buttonStyle(.plain)
    }
}
