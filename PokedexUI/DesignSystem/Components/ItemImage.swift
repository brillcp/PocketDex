import SwiftUI
import SwiftData

/// An item's sprite, looked up by its PokeAPI name in the stored items, for
/// places that only keep the name (the bag, a thrown item). Shows
/// `SpriteImage`'s placeholder when the item isn't stored.
struct ItemImage: View {
    @Query private var details: [ItemDetail]

    var style: SpriteImage.Style = .circle

    init(itemName: String, style: SpriteImage.Style = .circle) {
        self.style = style
        _details = Query(filter: #Predicate<ItemDetail> { $0.name == itemName })
    }

    var body: some View {
        SpriteImage(url: details.first?.sprites?.default, style: style)
    }
}
