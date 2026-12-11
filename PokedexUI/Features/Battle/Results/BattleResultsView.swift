import SwiftUI
import PokeBattleKit

/// After a battle won or drawn, or a catch: the player's Pokémon with the
/// experience it gained, its level, for a win the balance with the prize
/// money counting in and any item a wild Pokémon dropped, the moves it
/// learned, and its evolution when a level-up reached one.
///
/// Evolving is the player's choice: "Evolve" plays the evolution, "Not
/// now" keeps the Pokémon as it is until its next level-up. "Done"
/// leaves the results, and the battle with them (`onClose`).
///
/// Pushed over the battle, with no way back to it.
struct BattleResultsView: View {
    /// The wallet, already holding the prize money.
    @WalletMoney private var money: Int
    /// The reward animations, step by step: what's shown of the bar, the
    /// level, the money and the moves.
    @State private var sequence: BattleResultsSequence

    @State var viewModel: BattleResultsViewModel
    /// Leaves the results and the battle.
    let onClose: () -> Void

    init(viewModel: BattleResultsViewModel, onClose: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onClose = onClose
        _sequence = State(initialValue: BattleResultsSequence(reward: viewModel.reward))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: DesignKit.Spacing.Primitive.s24) {
                sprite
                headline
                experience
                foundItem
                newMoves
            }
            .padding(DesignKit.Spacing.Primitive.s16)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .safeAreaBar(edge: .bottom, content: bottomBar)
        .applyPokedexStyling(title: "results.title", navColor: .darkGrey)
        .foregroundStyle(.white)
        .navigationBarBackButtonHidden()
        .toolbarVisibility(.hidden, for: .tabBar)
        .task(playRewards)
        .onChange(of: viewModel.phase, revealEvolutionMoves)
        .sensoryFeedback(.selection, trigger: sequence.experiencePopups.shownCount)
        .sensoryFeedback(.selection, trigger: sequence.levelPopups.shownCount)
        .sensoryFeedback(.selection, trigger: sequence.moneyPopups.shownCount)
        .sensoryFeedback(.selection, trigger: sequence.hasShownDrop)
        .sensoryFeedback(.success, trigger: viewModel.phase) { _, new in new == .evolved }
    }
}

// MARK: - Private
private extension BattleResultsView {
    static let spriteSize: CGFloat = 200

    var isEvolving: Bool { viewModel.phase == .evolving }
    var name: String { viewModel.species.name.capitalized }
    var reward: BattleReward { viewModel.reward }

    /// Dances, glows white while it evolves, then turns into the new
    /// species.
    var sprite: some View {
        SpriteImage(url: viewModel.species.frontSprite, style: .plain)
            .frame(width: Self.spriteSize, height: Self.spriteSize)
            .brightness(isEvolving ? 1 : 0)
            .id(viewModel.species.id)
            .transition(.blurReplace)
            .animation(isEvolving ? .easeInOut(duration: 0.35).repeatForever() : .default, value: isEvolving)
            .phaseAnimator([0.0, 10.0]) { content, tilt in
                content.rotationEffect(.degrees(tilt))
            } animation: { _ in
                DesignKit.Animation.Primitive.bouncy35
            }
    }

    @ViewBuilder
    var headline: some View {
        switch viewModel.phase {
        case .summary:
            VStack(spacing: DesignKit.Spacing.Primitive.s12) {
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
            Text("results.evolving \(reward.species.name.capitalized)")
                .font(.pixel14)
                .multilineTextAlignment(.center)
        case .evolved:
            Text("results.evolved \(reward.species.name.capitalized) \(name)")
                .font(.pixel14)
                .multilineTextAlignment(.center)
        }
    }

    var experience: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s16) {
            HStack {
                Text("teamMember.xp \(sequence.shownGained.pixelFormatted) \(sequence.shownNeeded.pixelFormatted)")
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(sequence.shownGained)))
                    .animation(DesignKit.Animation.Primitive.easeInOut20, value: sequence.shownGained)
                    .overlay(alignment: .top) {
                        FloatingValuePopups(popups: sequence.experiencePopups.popups)
                    }
                Spacer()
                if sequence.shownLevel > reward.before.level {
                    Chip("results.grewTo \(sequence.shownLevel)", style: .success)
                        .contentTransition(.numericText(value: Double(sequence.shownLevel)))
                        .transition(.blurReplace)
                }
            }
            .font(.pixel12)
            Meter(value: sequence.barFraction, total: 1, tint: .cyan) {
                Text("results.toNextLevel \(reward.after.experienceToNextLevel.pixelFormatted)")
            }
            if reward.money > 0 {
                MoneyBadge(money: sequence.balance(from: money))
                    .overlay(alignment: .top) {
                        FloatingValuePopups(popups: sequence.moneyPopups.popups)
                    }
            }
        }
        .padding(DesignKit.Spacing.Primitive.s16)
        .background(Color.cardBackground)
        .animation(DesignKit.Animation.Primitive.bouncy25, value: sequence.shownLevel)
    }

    /// The item a beaten wild Pokémon dropped into "My bag", once it has
    /// come in.
    @ViewBuilder
    var foundItem: some View {
        if let drop = reward.drop, sequence.hasShownDrop {
            HStack(spacing: DesignKit.Spacing.Primitive.s16) {
                ItemImage(itemName: drop)
                    .frame(width: DesignKit.Spacing.Primitive.s32, height: DesignKit.Spacing.Primitive.s32)
                Text("results.foundItem \(drop.pretty)")
                    .font(.pixel12)
                Spacer()
            }
            .padding(DesignKit.Spacing.Primitive.s16)
            .background(Color.cardBackground)
            .transition(DesignKit.Animation.Transition.riseIn)
        }
    }

    /// One move cell per row, with its type, power and accuracy, each
    /// rising in as it's revealed, like the buttons.
    @ViewBuilder
    var newMoves: some View {
        let moves = viewModel.newMoves.prefix(sequence.shownMoveCount)
        if !moves.isEmpty {
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s8) {
                Text("results.newMoves")
                    .font(.pixel12)
                    .foregroundStyle(.secondary)
                // A stack rather than a lazy grid, so each cell's
                // transition plays as it's inserted.
                VStack(spacing: GridLayout.two.spacing) {
                    ForEach(moves, id: \.name) { move in
                        MoveCell(move: move, mode: .loadout(selected: false))
                            .equatable()
                            .transition(DesignKit.Animation.Transition.riseIn)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(DesignKit.Animation.Transition.riseIn)
        }
    }

    /// Nothing until the rewards have played; then the buttons rise in as
    /// on the move picker.
    @ViewBuilder
    func bottomBar() -> some View {
        if sequence.hasPlayedRewards {
            buttons.transition(DesignKit.Animation.Transition.riseIn)
        }
    }

    /// The evolution offer while it stands, otherwise Done; nothing
    /// while it evolves.
    var buttons: some View {
        Group {
            if let target = viewModel.evolutionOffer {
                VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                    Text("results.canEvolve \(name) \(target.name.capitalized)")
                        .font(.pixel14)
                        .lineSpacing(DesignKit.Spacing.Primitive.s12)
                        .multilineTextAlignment(.center)
                    HStack(spacing: DesignKit.Spacing.Primitive.s12) {
                        SecondaryCapsuleButton(icon: "xmark", title: "results.notNow", color: .white, action: declineEvolution)
                        PrimaryCapsuleButton(icon: "sparkles", title: "results.evolve", action: evolve)
                    }
                    .transition(DesignKit.Animation.Transition.riseIn)
                }
            } else if !isEvolving {
                SecondaryCapsuleButton(icon: "checkmark", title: "results.done", color: .white, action: onClose)
                    .transition(DesignKit.Animation.Transition.riseIn)
            }
        }
        .padding(.horizontal, DesignKit.Spacing.Primitive.s32)
        .padding(.bottom, DesignKit.Spacing.Primitive.s8)
    }

    /// The reward animations, from the bar to the buttons.
    func playRewards() async {
        await sequence.play(moveCount: viewModel.newMoves.count)
    }

    /// The moves learned by evolving come in once it has evolved.
    func revealEvolutionMoves() {
        guard viewModel.phase == .evolved else { return }
        Task { await sequence.revealMoves(upTo: viewModel.newMoves.count) }
    }

    func evolve() {
        Task { await viewModel.evolve() }
    }

    /// The offer bounces out and Done comes in.
    func declineEvolution() {
        withAnimation(DesignKit.Animation.Primitive.bouncy35) {
            viewModel.declineEvolution()
        }
    }
}

#if DEBUG
#Preview("Level-up and evolution") {
    NavigationStack {
        BattleResultsView(viewModel: BattleResultsViewModel(
            reward: PreviewSamples.reward(),
            store: PreviewSamples.store,
            catalog: PreviewSamples.catalog
        ), onClose: {})
    }
    .modelContainer(PreviewSamples.container)
}

#Preview("Item drop") {
    NavigationStack {
        BattleResultsView(viewModel: BattleResultsViewModel(
            reward: PreviewSamples.reward(levelUp: false, drop: "pecha-berry"),
            store: PreviewSamples.store,
            catalog: PreviewSamples.catalog
        ), onClose: {})
    }
    .modelContainer(PreviewSamples.container)
}

#Preview("No level-up") {
    NavigationStack {
        BattleResultsView(viewModel: BattleResultsViewModel(
            reward: PreviewSamples.reward(levelUp: false),
            store: PreviewSamples.store,
            catalog: PreviewSamples.catalog
        ), onClose: {})
    }
    .modelContainer(PreviewSamples.container)
}
#endif
