import SwiftUI
import SwiftData

/// Items tab listing PokeAPI item categories; tapping one pushes its items.
/// Shows a spinner behind the (empty) list while the first import runs.
struct ItemListView<ViewModel: ItemListViewModelProtocol>: View {
    @State var viewModel: ViewModel
    @State private var selectedItem: ItemData?
    @State private var showsBag = false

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
            .applyPokedexStyling(title: Tabs.items.title)
            .toolbar {
                ToolbarItem { myBag }
            }
            .navigationDestination(item: $selectedItem) { item in
                ItemDetailView(viewModel: ItemDetailViewModel(item: item))
            }
            .sheet(isPresented: $showsBag) {
                NavigationStack {
                    MyBagView()
                }
                .presentationDetents([.medium, .large])
            }
        }
    }
}

// MARK: - Private
private extension ItemListView {
    var myBag: some View {
        Button(MyBag.title, systemImage: MyBag.icon, action: showBag)
            .labelStyle(.iconOnly)
    }

    func showBag() {
        showsBag = true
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
