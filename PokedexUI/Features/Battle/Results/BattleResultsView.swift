import SwiftUI
import PokeBattleKit

/// After a battle won or drawn, or a catch: the player's Pokémon with the
/// experience it gained, its level, the prize money for a win, the moves it
/// learned, and its evolution when a level-up reached one.
///
/// Evolving is the player's choice: "Evolve" plays the evolution, "Not
/// now" keeps the Pokémon as it is until its next level-up. "Continue"
/// closes the results, and the battle with them.
struct BattleResultsView: View {
    @Environment(\.dismiss) private var dismiss
    /// The level and experience bar as they fill up, from before the
    /// battle to now.
    @State private var shownLevel: Int
    @State private var barFraction: Double
    /// "+1" floating over the level for each level gained.
    @State private var levelPopups = FloatingPopupStack()
    /// How many of the new moves are in, one by one once the bar has
    /// filled.
    @State private var shownMoveCount = 0

    @State var viewModel: BattleResultsViewModel

    init(viewModel: BattleResultsViewModel) {
        _viewModel = State(initialValue: viewModel)
        _shownLevel = State(initialValue: viewModel.reward.before.level)
        _barFraction = State(initialValue: viewModel.reward.before.progressToNextLevel)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DesignKit.Spacing.Primitive.s24) {
                    sprite
                    headline
                    experience
                    newMoves
                }
                .padding(DesignKit.Spacing.Primitive.s16)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .safeAreaBar(edge: .bottom, content: bottomBar)
//            .animation(DesignKit.Animation.Primitive.bouncy25, value: viewModel.phase)
//            .animation(DesignKit.Animation.Primitive.bouncy25, value: viewModel.declinedEvolution)
            .applyPokedexStyling(title: "results.title", navColor: .darkGrey)
            .foregroundStyle(.white)
        }
        .interactiveDismissDisabled()
        .task(fillBar)
        .onChange(of: viewModel.phase, revealEvolutionMoves)
        .sensoryFeedback(.selection, trigger: shownLevel)
        .sensoryFeedback(.success, trigger: viewModel.phase) { _, new in new == .evolved }
    }
}

// MARK: - Private
private extension BattleResultsView {
    static let spriteSize: CGFloat = 200

    var isEvolving: Bool { viewModel.phase == .evolving }
    var name: String { viewModel.species.name.capitalized }
    var reward: BattleReward { viewModel.reward }

    /// Glows white while it evolves, then turns into the new species.
    var sprite: some View {
        SpriteImage(url: viewModel.species.frontSprite, style: .plain)
            .frame(width: Self.spriteSize, height: Self.spriteSize)
            .brightness(isEvolving ? 1 : 0)
            .id(viewModel.species.id)
            .transition(.blurReplace)
            .animation(isEvolving ? .easeInOut(duration: 0.35).repeatForever() : .default, value: isEvolving)
    }

    @ViewBuilder
    var headline: some View {
        switch viewModel.phase {
        case .summary:
            VStack(spacing: DesignKit.Spacing.Primitive.s12) {
                Text(name).font(.pixel16)
                Text("battle.level \(shownLevel)")
                    .font(.pixel12)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(shownLevel)))
                    .overlay(alignment: .top) {
                        FloatingValuePopups(popups: levelPopups.popups)
                    }
            }
            .animation(DesignKit.Animation.Primitive.bouncy25, value: shownLevel)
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
                Text("results.experience \(reward.experience)")
                Spacer()
                if shownLevel > reward.before.level {
                    Chip("results.grewTo \(shownLevel)", style: .success)
                        .contentTransition(.numericText(value: Double(shownLevel)))
                        .transition(.blurReplace)
                }
            }
            .font(.pixel12)
            Meter(value: barFraction, total: 1, tint: .cyan) {
                Text("results.toNextLevel \(reward.after.experienceToNextLevel)")
            }
            if reward.money > 0 {
                Text("results.money \(reward.money)")
                    .font(.pixel12)
                    .foregroundStyle(.yellow)
            }
        }
        .padding(DesignKit.Spacing.Primitive.s16)
        .background(Color.cardBackground)
        .animation(DesignKit.Animation.Primitive.bouncy25, value: shownLevel)
    }

    /// One move cell per row, with its type, power and accuracy, each
    /// coming in as it's revealed.
    @ViewBuilder
    var newMoves: some View {
        let moves = viewModel.newMoves.prefix(shownMoveCount)
        if !moves.isEmpty {
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s8) {
                Text("results.newMoves")
                    .font(.pixel12)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.flexible())], spacing: GridLayout.two.spacing) {
                    ForEach(moves, id: \.name) { move in
                        MoveCell(move: move, mode: .loadout(selected: false))
                            .equatable()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(.move(edge: .trailing))
        }
    }

    /// The evolution offer while it stands, otherwise Continue; nothing
    /// while it evolves.
    @ViewBuilder
    func bottomBar() -> some View {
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
                    .transition(.blurReplace)
                }
            } else if !isEvolving {
                PrimaryCapsuleButton(icon: "arrow.right", title: "results.continue", action: dismiss.callAsFunction)
                    .transition(.blurReplace)
            }
        }
        .padding(.horizontal, DesignKit.Spacing.Primitive.s32)
        .padding(.bottom, DesignKit.Spacing.Primitive.s8)
    }

    /// Shows the experience gained, then the new moves. With a level-up:
    /// the bar fills to full, the level counts up one at a time with a
    /// "+1" over it, then the bar drains to zero and fills to where it is
    /// now. Without one, the bar just fills to where it is now.
    func fillBar() async {
        try? await Task.sleep(for: .milliseconds(400))
        if reward.levelledUp {
            await fill(to: 1)
            for level in (reward.before.level + 1)...reward.after.level {
                shownLevel = level
                showLevelPopup()
                try? await Task.sleep(for: .milliseconds(450))
            }
            await fill(to: 0, duration: 0.35)
        }
        await fill(to: reward.after.progressToNextLevel)
        await revealMoves()
    }

    /// Slides the bar to `end` and waits for it. Without a `duration`,
    /// longer fills take longer.
    func fill(to end: Double, duration: Double? = nil) async {
        let duration = duration ?? 0.25 + abs(end - barFraction) * 0.9
        withAnimation(.easeOut(duration: duration)) {
            barFraction = end
        }
        try? await Task.sleep(for: .seconds(duration + 0.15))
    }

    /// A "+1" rising over the level, gone once it has faded.
    func showLevelPopup() {
        levelPopups.show("+1", color: .green)
    }

    /// Brings in the new moves not shown yet, one after another.
    func revealMoves() async {
        while shownMoveCount < viewModel.newMoves.count {
            withAnimation(DesignKit.Animation.Primitive.snappy25) {
                shownMoveCount += 1
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    /// The moves learned by evolving come in once it has evolved.
    func revealEvolutionMoves() {
        guard viewModel.phase == .evolved else { return }
        Task { await revealMoves() }
    }

    func evolve() {
        Task { await viewModel.evolve() }
    }

    /// The offer bounces out and Continue comes in.
    func declineEvolution() {
        withAnimation(DesignKit.Animation.Primitive.bouncy35) {
            viewModel.declineEvolution()
        }
    }
}

#if DEBUG
#Preview("Level-up and evolution") {
    BattleResultsView(viewModel: BattleResultsViewModel(
        reward: PreviewSamples.reward(),
        store: PreviewSamples.store,
        catalog: PreviewSamples.catalog
    ))
    .modelContainer(PreviewSamples.container)
}

#Preview("No level-up") {
    BattleResultsView(viewModel: BattleResultsViewModel(
        reward: PreviewSamples.reward(levelUp: false),
        store: PreviewSamples.store,
        catalog: PreviewSamples.catalog
    ))
    .modelContainer(PreviewSamples.container)
}
#endif
