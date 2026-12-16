import SwiftUI

/// Full-width primary action button with pixel font and red glass tint.
/// While `isLoading` it swaps the icon for a spinner, shows `loadingTitle`,
/// and ignores taps.
struct PrimaryCapsuleButton: View {
    /// Its height, for a button lined up beside it.
    static let height = DesignKit.Spacing.Primitive.s24 + 2 * DesignKit.Spacing.Primitive.s16

    let icon: String
    let title: LocalizedStringKey
    var loadingTitle: LocalizedStringKey = "button.thinking"
    var isEnabled: Bool = true
    var isLoading: Bool = false
    let action: () -> Void

    @State private var tapTrigger = false

    var body: some View {
        Button {
            tapTrigger.toggle()
            action()
        } label: {
            HStack(spacing: DesignKit.Spacing.Primitive.s8) {
                if isLoading {
                    PixelSpinner(color: .white)
                } else {
                    Image(systemName: icon)
                }
                Text(isLoading ? loadingTitle : title)
            }
            .font(.pixel16)
            .frame(height: DesignKit.Spacing.Primitive.s24)
            .frame(maxWidth: .infinity)
            .padding(.vertical, DesignKit.Spacing.Primitive.s16)
            .foregroundStyle(.white)
        }
        .glassEffect(.regular.tint(.pokedexRed.opacity(0.8)).interactive())
        .disabled(!isEnabled || isLoading)
        .sensoryFeedback(.impact(weight: .medium), trigger: tapTrigger)
    }
}

/// Compact secondary action with clear glass and a caller-supplied tint,
/// for use over colored backgrounds (e.g. "Battle" on the detail screen,
/// tinted to match the sprite-derived text color). No loading state or
/// haptic, unlike `PrimaryCapsuleButton`.
struct SecondaryCapsuleButton: View {
    @State private var tapTrigger = false

    let icon: String
    let title: LocalizedStringKey
    let color: Color
    var isEnabled: Bool = true
    /// Stretches to the width it's given, as side by side in a row.
    var fillsWidth: Bool = false
    /// A fixed height, to match a button beside it (`PrimaryCapsuleButton.height`).
    var height: CGFloat? = nil
    let action: () -> Void

    var body: some View {
        Button {
            tapTrigger.toggle()
            action()
        } label: {
            Label(title, systemImage: icon)
                .font(.pixel14)
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .padding(.vertical, DesignKit.Spacing.Primitive.s10)
                .padding(.horizontal, DesignKit.Spacing.Primitive.s12)
                .frame(height: height)
                .foregroundStyle(color)
        }
        .glassEffect(.clear.interactive())
        .disabled(!isEnabled)
        .sensoryFeedback(.impact(weight: .medium), trigger: tapTrigger)
    }
}
