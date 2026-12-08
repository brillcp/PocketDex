import SwiftUI
import SwiftData

/// Sprite-over-name grid cell for a bag item, with a caller-supplied
/// accessory below (the count, with or without controls). Looks the item
/// up by its PokeAPI name, falling back to the name alone if the item
/// isn't stored.
struct BagItemCard<Accessory: View>: View {
    @Query private var details: [ItemDetail]

    let itemName: String
    let accessory: Accessory

    init(itemName: String, @ViewBuilder accessory: () -> Accessory) {
        self.itemName = itemName
        self.accessory = accessory()
        let name = itemName
        _details = Query(filter: #Predicate<ItemDetail> { $0.name == name })
    }

    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s16) {
            SpriteImage(url: details.first?.sprites?.default)
                .frame(width: DesignKit.Spacing.Primitive.s48, height: DesignKit.Spacing.Primitive.s48)
            Text(details.first?.prettyName ?? itemName.pretty)
                .font(.pixel12)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            accessory
        }
        .padding(DesignKit.Spacing.Primitive.s12)
        .frame(maxWidth: .infinity)
        .background(Color.cardBackground)
        .foregroundStyle(.white)
    }
}
