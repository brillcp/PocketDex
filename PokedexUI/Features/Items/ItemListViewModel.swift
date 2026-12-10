import Foundation
import Observation

/// Drives `ItemListView`: the item categories. The repository
/// writes to the store in the background; this class only reads the result
/// through `ItemCategoryReading` on the main context.
@MainActor
@Observable
final class ItemListViewModel {
    private let repository: any PokedexImporting
    private let store: any ItemCategoryReading

    /// Item categories, sorted by title.
    var items: [ItemData] = []
    /// A flag indicating whether data is currently being fetched.
    var isLoading: Bool = false
    /// `true` when the first import failed (usually no connection) and
    /// nothing is stored yet; the list offers a retry.
    var loadFailed = false

    init(store: any ItemCategoryReading, repository: any PokedexImporting) {
        self.repository = repository
        self.store = store
    }
}

// MARK: - Public functions

extension ItemListViewModel {
    /// Imports items on first launch if needed, then reads them from the store.
    /// No-op once items are loaded.
    func loadItems() async {
        guard !isLoading, items.isEmpty else { return }
        loadFailed = false

        items = await withLoadingState {
            // Downloads and imports off the main actor when nothing is
            // stored yet; the rows are then read through the main context.
            do {
                try await repository.loadItemsIfNeeded()
            } catch {
                loadFailed = true
                #if DEBUG
                print("ItemListViewModel: fetch failed: \(error)")
                #endif
            }
            return store.categories()
        }
    }
}

// MARK: - Private
private extension ItemListViewModel {
    func withLoadingState<T>(_ operation: () async throws -> T) async rethrows -> T {
        isLoading = true
        defer { isLoading = false }
        return try await operation()
    }
}
