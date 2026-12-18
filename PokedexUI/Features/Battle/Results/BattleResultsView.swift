import SwiftUI
import PokeBattleKit

/// After a battle won or drawn, or a catch: the player's Pokémon with the
/// experience it gained, its level, for a win the balance with the prize
/// money counting in, what it caught, any item a wild Pokémon dropped, the
/// moves it learned, and its evolution when a level-up reached one.
///
/// Evolving is the player's choice: "Evolve" plays the evolution, "Not
/// now" keeps the Pokémon as it is until its next level-up. "Done"
/// leaves the results, and the battle with them (`onClose`).
///
/// Pushed over the battle, with no way back to it.
struct BattleResultsView: View {
    @State private var viewModel: BattleResultsViewModel

    /// Leaves the results and the battle.
    let onClose: () -> Void

    init(viewModel: BattleResultsViewModel, onClose: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onClose = onClose
    }

    var body: some View {
        ScrollView {
            VStack(spacing: DesignKit.Spacing.Primitive.s24) {
                VStack(spacing: DesignKit.Spacing.Primitive.s0) {
                    ResultsSprite(species: viewModel.species, isEvolving: viewModel.phase == .evolving)
                    ResultsHeadline(viewModel: viewModel)
                }
                ExperienceCard(sequence: sequence, toNextLevel: reward.after.experienceToNextLevel)
                if reward.money > 0 {
                    WalletSection(sequence: sequence)
                }
                if let caught = reward.caught, sequence.hasReached(.caught) {
                    CaughtSection(caught: caught)
                }
                if let drop = reward.drop, sequence.hasReached(.drop) {
                    NewItemSection(itemName: drop)
                }
                if !shownMoves.isEmpty {
                    NewMovesSection(moves: shownMoves)
                }
            }
            .padding(.horizontal, DesignKit.Spacing.Primitive.s16)
            .padding(.bottom, DesignKit.Spacing.Primitive.s24)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .safeAreaBar(edge: .bottom, content: bottomBar)
        .applyPokedexStyling(title: "", navColor: .darkGrey)
        .foregroundStyle(.white)
        .navigationBarBackButtonHidden()
        .toolbarVisibility(.hidden, for: .tabBar)
        .task(viewModel.playResults)
        .sensoryFeedback(.selection, trigger: sequence.experiencePopups.shownCount)
        .sensoryFeedback(.success, trigger: sequence.levelPopups.shownCount)
        .sensoryFeedback(.selection, trigger: sequence.moneyPopups.shownCount)
        .sensoryFeedback(.selection, trigger: sequence.step, condition: bringsInRow)
        .sensoryFeedback(.success, trigger: viewModel.phase, condition: hasEvolved)
    }
}

// MARK: - Private
private extension BattleResultsView {
    var sequence: BattleResultsSequence { viewModel.sequence }
    var reward: BattleReward { viewModel.reward }

    /// The new moves revealed so far.
    var shownMoves: [Move] {
        Array(viewModel.newMoves.prefix(sequence.shownMoveCount))
    }

    /// Nothing until the rewards have played; then the buttons rise in as
    /// on the move picker.
    @ViewBuilder
    func bottomBar() -> some View {
        if sequence.hasReached(.done) {
            ResultsButtons(viewModel: viewModel, onClose: onClose)
                .transition(DesignKit.Animation.Transition.riseIn)
        }
    }

    /// A row came in: the caught Pokémon or a dropped item.
    func bringsInRow(_ old: BattleResultsSequence.Step, _ new: BattleResultsSequence.Step) -> Bool {
        new == .caught || new == .drop
    }

    func hasEvolved(_ old: BattleResultsViewModel.Phase, _ new: BattleResultsViewModel.Phase) -> Bool {
        new == .evolved
    }
}

#if DEBUG
#Preview("Win") {
    NavigationStack {
        BattleResultsView(viewModel: BattleResultsViewModel(
            reward: PreviewSamples.reward(drop: "pecha-berry"),
            store: PreviewSamples.store,
            catalog: PreviewSamples.catalog,
            audioPlayer: AudioPlayer()
        ), onClose: {})
    }
    .modelContainer(PreviewSamples.container)
}

#Preview("Catch") {
    NavigationStack {
        BattleResultsView(viewModel: BattleResultsViewModel(
            reward: PreviewSamples.reward(caught: true),
            store: PreviewSamples.store,
            catalog: PreviewSamples.catalog,
            audioPlayer: AudioPlayer()
        ), onClose: {})
    }
    .modelContainer(PreviewSamples.container)
}
#endif
