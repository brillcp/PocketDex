import SwiftUI

/// A card row in a results section: a small image, a name, and an
/// optional detail beside it.
struct ResultsRow<Leading: View>: View {
    let title: String
    var detail: LocalizedStringKey? = nil
    @ViewBuilder let image: () -> Leading

    var body: some View {
        HStack(spacing: DesignKit.Spacing.Primitive.s16) {
            image()
                .frame(width: DesignKit.Spacing.Primitive.s32, height: DesignKit.Spacing.Primitive.s32)
            Text(title)
                .font(.pixel12)
            if let detail {
                Text(detail)
                    .font(.pixel12)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(DesignKit.Spacing.Primitive.s16)
        .background(Color.cardBackground)
    }
}
