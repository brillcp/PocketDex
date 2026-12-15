import Foundation

/// Drives `ItemDetailView`: the items of one `ItemData` category.
@MainActor
@Observable
final class ItemDetailViewModel {
    let item: ItemData
    /// Sorted once, when the screen opens.
    let items: [ItemDetail]

    init(item: ItemData) {
        self.item = item
        self.items = item.items.sorted(by: { $0.name < $1.name })
    }
}

// MARK: - Public functions

extension ItemDetailViewModel {
    /// The title representing this group of items.
    var title: String {
        item.title.pretty
    }
}
