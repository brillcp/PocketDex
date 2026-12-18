import SwiftUI

/// "XP 86 / 231" over the experience bar, counting along as the bar fills,
/// and how much the next level takes.
struct ExperienceCard: View {
    let sequence: BattleResultsSequence
    /// Experience points from where it ends up to the next level.
    let toNextLevel: Int

    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s16) {
            Text("teamMember.xp \(sequence.shownGained.pixelFormatted) \(sequence.shownNeeded.pixelFormatted)")
                .font(.pixel16)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(sequence.shownGained)))
                .animation(DesignKit.Animation.Primitive.easeInOut20, value: sequence.shownGained)
                .overlay(alignment: .top) {
                    FloatingValuePopups(popups: sequence.experiencePopups.popups)
                }
            Meter(value: sequence.barFraction, total: 1, tint: .cyan) {
                Text("results.toNextLevel \(toNextLevel.pixelFormatted)")
            }
        }
        .padding(DesignKit.Spacing.Primitive.s16)
        .background(Color.cardBackground)
        .animation(DesignKit.Animation.Primitive.bouncy25, value: sequence.shownLevel)
    }
}
