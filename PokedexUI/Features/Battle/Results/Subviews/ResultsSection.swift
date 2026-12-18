import SwiftUI

/// A part of the results under a small title: the wallet, what was caught,
/// a new item or the new moves. Rises in with its content.
struct ResultsSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s8) {
            Text(title)
                .font(.pixel12)
                .foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .transition(DesignKit.Animation.Transition.riseIn)
    }
}
