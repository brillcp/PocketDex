import SwiftUI

/// A bar with a caption under it, for HP and experience, so every meter
/// in the app looks the same: the battle's HP cards, the fighter picker's
/// rows and the battle results.
///
/// The bar is drawn here rather than with `ProgressView`, whose fill
/// cross-fades to a new value instead of sliding: an animated change
/// here grows or shrinks the fill.
struct Meter<Caption: View>: View {
    let value: Double
    let total: Double
    let tint: Color
    @ViewBuilder let caption: Caption

    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s6) {
            Capsule()
                .fill(.quinary)
                .frame(height: DesignKit.Spacing.Primitive.s4)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(tint)
                            .frame(width: proxy.size.width * fraction)
                    }
                }
            caption
                .font(.pixel9)
                .foregroundStyle(.secondary)
        }
    }

    /// 0...1 of the bar filled.
    private var fraction: Double {
        min(1, max(0, value / max(total, 1)))
    }
}

extension Color {
    /// An HP bar's color: green above half, yellow above a fifth, red below.
    /// The same in both color schemes, rather than the system's darker
    /// dark-mode green and yellow.
    static func hp(current: Int, max: Int) -> Color {
        let ratio = Double(current) / Double(Swift.max(1, max))
        if ratio > 0.5 { return hpGreen }
        if ratio > 0.2 { return hpYellow }
        return .pokedexRed
    }

    private static let hpGreen = Color(uiColor: .systemGreen.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)))
    private static let hpYellow = Color(uiColor: .systemYellow.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)))
}
