import SwiftUI

/// Sprite-over-name grid cell for a bag item, with a caller-supplied
/// accessory below (the count, with or without controls).
struct BagItemCard<Accessory: View>: View {
    let itemName: String
    let accessory: Accessory

    init(itemName: String, @ViewBuilder accessory: () -> Accessory) {
        self.itemName = itemName
        self.accessory = accessory()
    }

    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s16) {
            ItemImage(itemName: itemName)
                .frame(width: DesignKit.Spacing.Primitive.s48, height: DesignKit.Spacing.Primitive.s48)
            // The same display name `ItemDetail.prettyName` stores.
            Text(itemName.pretty)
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
