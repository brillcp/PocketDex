import SwiftUI

/// The Pokémon's name and its level, counting up through the level-ups;
/// while it evolves and after, what's happening.
struct ResultsHeadline: View {
    let viewModel: BattleResultsViewModel

    var body: some View {
        switch viewModel.phase {
        case .summary:
            HStack(spacing: DesignKit.Spacing.Primitive.s12) {
                Text(name).font(.pixel16)
                Text("battle.level \(sequence.shownLevel)")
                    .font(.pixel12)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(sequence.shownLevel)))
                    .overlay(alignment: .top) {
                        FloatingValuePopups(popups: sequence.levelPopups.popups)
                    }
            }
            .animation(DesignKit.Animation.Primitive.bouncy25, value: sequence.shownLevel)
        case .evolving:
            Text("results.evolving \(foughtAs)")
                .font(.pixel14)
                .multilineTextAlignment(.center)
        case .evolved:
            Text("results.evolved \(foughtAs) \(name)")
                .font(.pixel14)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Private
private extension ResultsHeadline {
    var sequence: BattleResultsSequence { viewModel.sequence }
    var name: String { viewModel.species.name.capitalized }
    var foughtAs: String { viewModel.reward.species.name.capitalized }
}
