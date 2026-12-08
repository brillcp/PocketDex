import SwiftData

/// One item in "My bag": how many of it the player carries into battles.
///
/// Keyed by the item's PokeAPI name rather than related to `ItemDetail`,
/// because item rows are deleted and re-imported when the item import
/// format changes; the bag must survive that.
@Model
final class BagItem {
    @Attribute(.unique) var itemName: String
    var quantity: Int

    init(itemName: String, quantity: Int) {
        self.itemName = itemName
        self.quantity = quantity
    }
}
