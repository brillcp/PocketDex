import SwiftUI
import PokeBattleKit

/// HP gauge card for one battle combatant. `Equatable` (used with
/// `.equatable()`) so animator ticks that rebuild the arena skip cards whose
/// HP and status didn't change.
struct HPCard: View, Equatable {
    let name: String
    let level: Int
    let currentHP: Int
    let maxHP: Int
    let status: Status

    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s8) {
            HStack {
                Text(name).font(.pixel14)
                Text("battle.level \(level)")
                    .font(.pixel12)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(level)))
                    .animation(DesignKit.Animation.Primitive.snappy, value: level)
                if status != .none {
                    Chip(status.displayName, style: .custom(background: status.color.opacity(0.4), foreground: status.color))
                        .environment(\.colorScheme, .dark)
                }
            }
            Meter(value: Double(currentHP), total: Double(maxHP), tint: .hp(current: currentHP, max: maxHP)) {
                Text(verbatim: "\(currentHP.pixelFormatted) / \(maxHP.pixelFormatted)")
                    .contentTransition(.numericText(value: Double(currentHP)))
            }
            .animation(DesignKit.Animation.Primitive.bouncy25, value: currentHP)
        }
        .padding(DesignKit.Spacing.Primitive.s12)
        .glassEffect(.clear, in: RoundedRectangle.card)
    }
}
