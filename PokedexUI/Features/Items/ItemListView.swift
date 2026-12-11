import SwiftUI
import SwiftData

/// Items tab listing PokeAPI item categories; tapping one pushes its items.
/// The money shows in the toolbar, beside the button that opens the
/// Market as a sheet.
/// Shows a spinner behind the (empty) list while the first import runs.
struct ItemListView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.viewModels) private var viewModels

    @State private var selectedItem: ItemData?
    @State private var showsMarket = false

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
                ToolbarItem(placement: .topBarTrailing) {
                    Button(Market.title, systemImage: Market.icon, action: showMarket)
                }
            }
            .navigationDestination(item: $selectedItem) { item in
                ItemDetailView(viewModel: ItemDetailViewModel(item: item))
            }
            .sheet(isPresented: $showsMarket) {
                NavigationStack {
                    MarketView(viewModel: viewModels.market())
                }
                .presentationDetents([.large])
            }
        }
    }
}

// MARK: - Private
private extension ItemListView {
    func showMarket() {
        showsMarket = true
    }

    func itemRow(for item: ItemData) -> some View {
        Button {
            selectedItem = item
        } label: {
            ItemRowView(item: item)
        }
        .buttonStyle(.plain)
    }
}
