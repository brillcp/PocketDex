import SwiftUI

/// Full item row for the detail screen with sprite, name, and effect text,
/// and an optional trailing accessory (e.g. the bag count).
struct ItemDetailRowView<Accessory: View>: View {
    let item: ItemDetail
    let accessory: Accessory

    init(item: ItemDetail, @ViewBuilder accessory: () -> Accessory) {
        self.item = item
        self.accessory = accessory()
    }

    var body: some View {
        let effect = item.prettyEffect
        HStack(spacing: DesignKit.Spacing.Primitive.s16) {
            HStack(alignment: effect.isEmpty ? .center : .top, spacing: DesignKit.Spacing.Primitive.s16) {
                SpriteImage(url: item.sprites?.default)
                    .frame(width: 38)

                VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s16) {
                    Text(item.prettyName)
                    if !effect.isEmpty {
                        Text(effect)
                            .foregroundStyle(.secondary)
                            .lineHeight(.loose)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            accessory
        }
        .padding(DesignKit.Spacing.Primitive.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardBackground)
    }
}

extension ItemDetailRowView where Accessory == EmptyView {
    init(item: ItemDetail) {
        self.init(item: item) { EmptyView() }
    }
}
