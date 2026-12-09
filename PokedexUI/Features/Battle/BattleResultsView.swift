import SwiftUI
import PokeBattleKit

/// After a wild battle won or a catch: the player's Pokémon with the
/// experience it gained, its level, the moves it learned, and its
/// evolution when a level-up reached one.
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
            .animation(DesignKit.Animation.Primitive.snappy25, value: viewModel.phase)
            .animation(DesignKit.Animation.Primitive.snappy25, value: viewModel.declinedEvolution)
            .applyPokedexStyling(title: "results.title", navColor: .darkGrey)
            .foregroundStyle(.white)
        }
        .interactiveDismissDisabled()
        .task(fillBar)
        .sensoryFeedback(.increase, trigger: shownLevel)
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
            .animation(isEvolving ? .easeInOut(duration: 0.35).repeatForever() : .default, value: isEvolving)
            .id(viewModel.species.id)
            .transition(.blurReplace)
    }

    @ViewBuilder
    var headline: some View {
        switch viewModel.phase {
        case .summary:
            VStack(spacing: DesignKit.Spacing.Primitive.s8) {
                Text(name).font(.pixel16)
                Text("battle.level \(shownLevel)")
                    .font(.pixel12)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(shownLevel)))
                    .animation(DesignKit.Animation.Primitive.snappy, value: shownLevel)
            }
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
            .animation(DesignKit.Animation.Primitive.snappy, value: shownLevel)
            ProgressView(value: barFraction)
                .tint(.cyan)
            Text("results.toNextLevel \(reward.after.experienceToNextLevel)")
                .font(.pixel12)
                .foregroundStyle(.secondary)
        }
        .padding(DesignKit.Spacing.Primitive.s16)
        .background(Color.cardBackground)
    }

    /// One move cell per row, with its type, power and accuracy.
    @ViewBuilder
    var newMoves: some View {
        let moves = viewModel.newMoves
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
        }
    }

    /// The evolution offer while it stands, otherwise Continue; nothing
    /// while it evolves.
    @ViewBuilder
    func bottomBar() -> some View {
        Group {
            if let target = viewModel.evolutionOffer {
                VStack(spacing: DesignKit.Spacing.Primitive.s12) {
                    Text("results.canEvolve \(name) \(target.name.capitalized)")
                        .font(.pixel14)
                        .multilineTextAlignment(.center)
                    HStack(spacing: DesignKit.Spacing.Primitive.s12) {
                        SecondaryCapsuleButton(icon: "xmark", title: "results.notNow", color: .white, action: viewModel.declineEvolution)
                        PrimaryCapsuleButton(icon: "sparkles", title: "results.evolve", action: evolve)
                    }
                }
            } else if !isEvolving {
                PrimaryCapsuleButton(icon: "arrow.right", title: "results.continue", action: dismiss.callAsFunction)
            }
        }
        .padding(.horizontal, DesignKit.Spacing.Primitive.s32)
        .padding(.bottom, DesignKit.Spacing.Primitive.s8)
        .transition(.move(edge: .bottom).combined(with: .blurReplace))
    }

    /// Fills the bar with the experience gained: up to full and over again
    /// at each new level, then on to where it is now. Longer fills take
    /// longer.
    func fillBar() async {
        try? await Task.sleep(for: .milliseconds(400))
        for fill in reward.barFills {
            shownLevel = fill.level
            barFraction = fill.start
            let duration = 0.25 + (fill.end - fill.start) * 0.9
            withAnimation(.easeOut(duration: duration)) {
                barFraction = fill.end
            }
            try? await Task.sleep(for: .seconds(duration + 0.15))
        }
    }

    func evolve() {
        Task { await viewModel.evolve() }
    }
}
