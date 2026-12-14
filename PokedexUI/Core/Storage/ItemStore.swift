import Foundation
import SwiftData

/// The imported item categories, for the Items tab.
@MainActor
protocol ItemCategoryReading {
    /// Every item category, sorted by title; empty before the import.
    func categories() -> [ItemData]
}

/// `ItemCategoryReading` on the app's SwiftData store, through the main
/// context: the imported `ItemData` categories.
@MainActor
struct ItemStore: ItemCategoryReading {
    let modelContext: ModelContext

    func categories() -> [ItemData] {
        (try? modelContext.fetch(FetchDescriptor<ItemData>(sortBy: [SortDescriptor(\.title)]))) ?? []
    }

}
