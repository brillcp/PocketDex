import Foundation
import SwiftData

/// The imported item categories, for the Items tab.
@MainActor
protocol ItemCategoryReading {
    /// Every item category, sorted by title; empty before the import.
    func categories() -> [ItemData]
}

/// `ItemCategoryReading` and `ItemPricing` on the app's SwiftData store,
/// through the main context: the imported `ItemData` categories, and each
/// item's PokeAPI price from its `ItemDetail.cost`.
@MainActor
struct ItemStore: ItemCategoryReading, ItemPricing {
    let modelContext: ModelContext

    func categories() -> [ItemData] {
        (try? modelContext.fetch(FetchDescriptor<ItemData>(sortBy: [SortDescriptor(\.title)]))) ?? []
    }

    func price(of itemName: String) -> Int? {
        let descriptor = FetchDescriptor<ItemDetail>(predicate: #Predicate { $0.name == itemName })
        return (try? modelContext.fetch(descriptor).first)?.cost
    }
}
