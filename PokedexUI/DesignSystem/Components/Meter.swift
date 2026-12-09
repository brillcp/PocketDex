import SwiftUI

/// A bar with a caption under it, for HP and experience, so every meter
/// in the app looks the same: the battle's HP cards and the fighter
/// picker's rows.
struct Meter<Caption: View>: View {
    let value: Double
    let total: Double
    let tint: Color
    @ViewBuilder let caption: Caption

    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s6) {
            ProgressView(value: min(value, total), total: max(total, 1))
                .tint(tint)
            caption
                .font(.pixel9)
                .foregroundStyle(.secondary)
        }
    }
}

extension Color {
    /// An HP bar's color: green above half, yellow above a fifth, red below.
    static func hp(current: Int, max: Int) -> Color {
        let ratio = Double(current) / Double(Swift.max(1, max))
        if ratio > 0.5 { return .green }
        if ratio > 0.2 { return .yellow }
        return .pokedexRed
    }
}
