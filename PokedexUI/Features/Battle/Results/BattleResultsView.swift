import SwiftUI
import PokeBattleKit

/// After a battle won or drawn, or a catch: the player's Pokémon with the
/// experience it gained, its level, for a win the balance with the prize
/// money counting in, the moves it learned, and its evolution when a
/// level-up reached one.
///
/// Evolving is the player's choice: "Evolve" plays the evolution, "Not
/// now" keeps the Pokémon as it is until its next level-up. "Continue"
/// closes the results, and the battle with them.
struct BattleResultsView: View {
    @Environment(\.dismiss) private var dismiss
    /// The wallet, already holding the prize money.
    @WalletMoney private var money: Int
    /// The level and experience bar as they fill up, from before the
    /// battle to now.
    @State private var shownLevel: Int
    @State private var barFraction: Double
    /// "+1" floating over the level for each level gained.
    @State private var levelPopups = FloatingPopupStack()
    /// "+$100" floating over the balance once the bar has filled.
    @State private var moneyPopups = FloatingPopupStack()
    /// The prize money has floated up, so the balance shows it.
    @State private var hasAddedMoney = false
    /// How many of the new moves are in, one by one once the bar has
    /// filled.
    @State private var shownMoveCount = 0
    /// The experience, money and moves have all played; only then do
    /// Continue, or the evolution offer, come in.
    @State private var hasPlayedRewards = false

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
            .applyPokedexStyling(title: "results.title", navColor: .darkGrey)
            .foregroundStyle(.white)
        }
        .interactiveDismissDisabled()
        .task(fillBar)
        .onChange(of: viewModel.phase, revealEvolutionMoves)
        .sensoryFeedback(.selection, trigger: levelPopups.shownCount)
        .sensoryFeedback(.selection, trigger: moneyPopups.shownCount)
        .sensoryFeedback(.success, trigger: viewModel.phase) { _, new in new == .evolved }
    }
}

// MARK: - Private
private extension BattleResultsView {
    static let spriteSize: CGFloat = 200

    var isEvolving: Bool { viewModel.phase == .evolving }
    var name: String { viewModel.species.name.capitalized }
    var reward: BattleReward { viewModel.reward }

    /// The balance before this battle's prize, then with it once it has
    /// floated up.
    var shownBalance: Int {
        hasAddedMoney ? money : max(0, money - reward.money)
    }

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
                Text("results.experience \(reward.experience.pixelFormatted)")
                Spacer()
                if shownLevel > reward.before.level {
                    Chip("results.grewTo \(shownLevel)", style: .success)
                        .contentTransition(.numericText(value: Double(shownLevel)))
                        .transition(.blurReplace)
                }
            }
            .font(.pixel12)
            Meter(value: barFraction, total: 1, tint: .cyan) {
                Text("results.toNextLevel \(reward.after.experienceToNextLevel.pixelFormatted)")
            }
            if reward.money > 0 {
                MoneyBadge(money: shownBalance)
                    .overlay(alignment: .top) {
                        FloatingValuePopups(popups: moneyPopups.popups)
                    }
            }
        }
        .padding(DesignKit.Spacing.Primitive.s16)
        .background(Color.cardBackground)
        .animation(DesignKit.Animation.Primitive.bouncy25, value: shownLevel)
    }

    /// One move cell per row, with its type, power and accuracy, each
    /// sliding up from the bottom as it's revealed, like the buttons.
    @ViewBuilder
    var newMoves: some View {
        let moves = viewModel.newMoves.prefix(shownMoveCount)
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
                            .transition(.move(edge: .bottom).combined(with: .blurReplace))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(.move(edge: .bottom).combined(with: .blurReplace))
        }
    }

    /// Nothing until the rewards have played; then the buttons slide up
    /// from the bottom as on the move picker.
    @ViewBuilder
    func bottomBar() -> some View {
        if hasPlayedRewards {
            buttons.transition(.move(edge: .bottom).combined(with: .blurReplace))
        }
    }

    /// The evolution offer while it stands, otherwise Continue; nothing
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

    /// Shows the experience gained, then the prize money, then the new
    /// moves, and then the buttons. With a level-up: the bar fills to full,
    /// the level counts up one at a time with a "+1" over it, then the bar
    /// drains to zero and fills to where it is now. Without one, the bar
    /// just fills to where it is now. A win then floats "+$100" over the
    /// balance.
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
        await showMoneyPopup()
        await revealMoves()
        withAnimation(DesignKit.Animation.Primitive.snappy20) {
            hasPlayedRewards = true
        }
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

    /// "+$100" rising over the balance, for a win, as the balance
    /// counts up to include it; waits for it before the moves come in.
    func showMoneyPopup() async {
        guard reward.money > 0 else { return }
        moneyPopups.show(Localized("money.gained", reward.money.pixelFormatted), color: .yellow)
        hasAddedMoney = true
        try? await Task.sleep(for: .milliseconds(450))
    }

    /// Brings in the new moves not shown yet, one after another.
    func revealMoves() async {
        while shownMoveCount < viewModel.newMoves.count {
            withAnimation(DesignKit.Animation.Primitive.snappy20) {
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
