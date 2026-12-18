import SwiftUI
import PokeBattleKit

/// HP gauge card for one battle combatant. `Equatable` (used with
/// `.equatable()`) so animator ticks that rebuild the arena skip cards whose
/// HP and status didn't change.
///
/// The bar takes longer the more of it moves: a scratch drains it quickly,
/// a one-hit KO slowly.
struct HPCard: View, Equatable {
    /// How long the bar takes to move, in seconds: at least `minimum`, and
    /// `minimum + perFullBar` across the whole bar.
    private enum BarDuration {
        static let minimum = 0.25
        static let perFullBar = 0.75
    }

    /// The HP the bar shows, following `currentHP` at its own pace.
    @State private var shownHP: Int

    let name: String
    let level: Int
    let currentHP: Int
    let maxHP: Int
    let status: Status

    init(name: String, level: Int, currentHP: Int, maxHP: Int, status: Status) {
        self.name = name
        self.level = level
        self.currentHP = currentHP
        self.maxHP = maxHP
        self.status = status
        _shownHP = State(initialValue: currentHP)
    }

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
                }
            }
            Meter(value: Double(shownHP), total: Double(maxHP), tint: .hp(current: shownHP, max: maxHP)) {
                Text(verbatim: "\(shownHP.pixelFormatted) / \(maxHP.pixelFormatted)")
                    .contentTransition(.numericText(value: Double(shownHP)))
            }
        }
        .padding(DesignKit.Spacing.Primitive.s12)
        .glassEffect(.clear, in: RoundedRectangle.card)
        .onChange(of: currentHP, moveBar)
    }

    static func == (lhs: HPCard, rhs: HPCard) -> Bool {
        lhs.name == rhs.name && lhs.level == rhs.level && lhs.currentHP == rhs.currentHP
            && lhs.maxHP == rhs.maxHP && lhs.status == rhs.status
    }
}

// MARK: - Private
private extension HPCard {
    /// Moves the bar from `old` to `new`, slower the further it goes.
    func moveBar(from old: Int, to new: Int) {
        let share = Double(abs(new - old)) / Double(max(1, maxHP))
        let seconds = BarDuration.minimum + min(1, share) * BarDuration.perFullBar
        withAnimation(.bouncy(duration: seconds)) {
            shownHP = new
        }
    }
}
