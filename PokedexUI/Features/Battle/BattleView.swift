import SwiftUI
import SwiftData
import PokeBattleKit

/// Gameboy-styled turn-based battle screen.
///
/// Shared by single-player (`BattleViewModel`, AI opponent) and multiplayer
/// (`MultiplayerBattleViewModel`, remote peer): both conform to
/// `BattleViewModelProtocol`, so this view renders the view model's
/// `BattleStage` (state, log, animator cues) and forwards move taps and items
/// picked from the bag. A battle that supports a rematch passes `rematch` too;
/// a battle with an after-battle passes `conclusion`: once it's over, a win, a
/// draw or a catch moves on to the results by itself, and a loss offers Back.
///
/// The animations live in `BattleArena`, `ThrownItemLayer` and the battle
/// haptics (`battleFeedback`), each in `Subviews/`, so this screen only redraws
/// for turn-level changes (state, log, winner, resolving flag).
struct BattleView<ViewModel: BattleViewModelProtocol>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.viewModels) private var viewModels
    @Query private var savedBag: [BagItem]
    @State private var showsBag = false
    /// The results screen, pushed once Continue is tapped after a win or a
    /// catch.
    @State private var results: BattleResultsViewModel?
    /// Where each sprite and the bag button sit on screen, for aiming
    /// thrown items.
    @State private var spriteFrames: [Side: CGRect] = [:]
    @State private var bagFrame: CGRect?
    @State var viewModel: ViewModel
    /// Offers a rematch once the battle is over; `nil` for battles that
    /// can't have one (a battle between two devices).
    var rematch: (any BattleRematching)?
    /// Moves on to the results once the battle is over, or offers Back
    /// after a loss; `nil` for battles with no after-battle.
    var conclusion: (any BattleConcluding)?
    /// Opens the Market from the bag, with what's bought there usable at
    /// once; `nil` for battles that can't (a battle between two devices).
    var restocking: (any BattleRestocking)?
    /// Leaves the battle and the results pushed over it, both at once: the
    /// screen that pushed the battle clears it. (`dismiss` can't, from
    /// under the results.)
    var leave: () -> Void

    var body: some View {
        content
            .applyPokedexStyling(
                title: "battle.title \(viewModel.stage.playerName) \(viewModel.stage.opponentName)",
                navColor: .darkGrey
            )
            .foregroundStyle(.white)
            .toolbarVisibility(.hidden, for: .tabBar)
            .task { await viewModel.prepare() }
            .battleFeedback(animator: viewModel.stage.animator)
            .sheet(isPresented: $showsBag) {
                if let state = viewModel.stage.state {
                    BattleBagSheet(state: state, onRestock: onRestock, onUse: use)
                }
            }
            .onChange(of: canContinue, showResults)
            .navigationDestination(item: $results) { results in
                BattleResultsView(viewModel: results, onClose: leave)
            }
            .sensoryFeedback(trigger: viewModel.stage.winner) { _, new in
                switch new {
                case .player: return .success
                case .opponent: return .error
                case .none: return nil
                }
            }
    }

}

// MARK: - Private
private extension BattleView {
    @ViewBuilder
    var content: some View {
        if let error = viewModel.stage.errorMessage {
            Text(error)
                .foregroundStyle(.secondary)
                .font(.pixel14)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(DesignKit.Spacing.Primitive.s16)
                .lineHeight(.loose)
        } else if let state = viewModel.stage.state {
            battleLayout(state: state)
        }
    }

    func battleLayout(state: BattleState) -> some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s0) {
            Spacer()
            BattleArena(
                state: state,
                animator: viewModel.stage.animator,
                winner: viewModel.stage.winner,
                playerLevel: viewModel.stage.playerLevel,
                spriteFrames: $spriteFrames
            )
            .padding(.horizontal, DesignKit.Spacing.Primitive.s16)
            BattleLogFeed(log: viewModel.stage.log)
                .padding(.horizontal, DesignKit.Spacing.Primitive.s16)
            HStack(spacing: GridLayout.two.spacing) {
                moveGrid(state: state)
                    .frame(maxWidth: .infinity)
                if !savedBag.isEmpty {
                    bagColumn
                }
            }
            .disabled(!viewModel.canAct)
            .opacity(viewModel.canAct ? 1 : Opacity.disabled)
            .animation(DesignKit.Animation.Primitive.easeInOut20, value: viewModel.canAct)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .overlay {
                HStack(spacing: DesignKit.Spacing.Primitive.s12) {
                    if canRestart {
                        SecondaryCapsuleButton(icon: DesignKit.Icon.rematch, title: "battle.rematch", color: .white, action: restart)
                            .transition(DesignKit.Animation.Transition.riseIn)
                    }
                    if canGoBack {
                        SecondaryCapsuleButton(icon: DesignKit.Icon.back, title: "battle.back", color: .white, action: dismiss.callAsFunction)
                            .transition(DesignKit.Animation.Transition.riseIn)
                    }
                }
            }
            .animation(DesignKit.Animation.Primitive.bouncy25, value: canRestart)
            .animation(DesignKit.Animation.Primitive.bouncy25, value: canGoBack)
        }
        .frame(maxHeight: .infinity)
        .coordinateSpace(.named(BattleScreen.space))
        .overlay(alignment: .topLeading) {
            ThrownItemLayer(animator: viewModel.stage.animator, spriteFrames: spriteFrames, bagFrame: bagFrame)
        }
        .padding(.bottom)
    }

    /// Narrow column right of the moves, as tall as both rows: the bag
    /// icon over how many items may still be used this battle.
    var bagColumn: some View {
        Button(action: showBag) {
            VStack(spacing: DesignKit.Spacing.Primitive.s8) {
                Image(systemName: MyBag.icon)
                    .font(.system(size: DesignKit.Spacing.Primitive.s24))
                if let left = viewModel.stage.itemUsesLeft {
                    Text("\(left)")
                        .font(.pixel12)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(left)))
                }
            }
            .frame(width: DesignKit.Spacing.Primitive.s64)
            .frame(maxHeight: .infinity)
            .background(Color.cardBackground)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named(BattleScreen.space))
        } action: { frame in
            bagFrame = frame
        }
        .animation(DesignKit.Animation.Primitive.easeInOut20, value: viewModel.stage.itemUsesLeft)
    }

    /// Only battles that support it (`rematch`), once they're over.
    var canRestart: Bool {
        rematch?.canRestart ?? false
    }

    func restart() {
        guard let rematch else { return }
        Task { await rematch.restart() }
    }

    /// Only battles with an after-battle (`conclusion`), once it has
    /// played.
    var canContinue: Bool {
        conclusion?.canContinue ?? false
    }

    /// After a loss: there are no results, so Back to where the battle
    /// started.
    var canGoBack: Bool {
        canContinue && conclusion?.reward == nil
    }

    /// On to the results by itself after a win, a draw or a catch.
    func showResults() {
        guard canContinue, results == nil, let reward = conclusion?.reward else { return }
        results = viewModels.battleResults(for: reward)
    }

    /// Opens the Market from the bag, in battles that can (`restocking`).
    var onRestock: (() -> Void)? {
        guard let restocking else { return nil }
        return { restocking.restockBag() }
    }

    func showBag() {
        showsBag = true
    }

    func use(_ item: BattleItem, on moveName: String?) {
        showsBag = false
        Task { await viewModel.perform(.item(item, moveName: moveName)) }
    }

    /// `MoveCell` is equatable, so a turn doesn't re-render the cells. The
    /// whole panel (moves and bag) is disabled together while the player
    /// can't act, and a move out of PP on its own. Once every move is out,
    /// Struggle takes their place, as in the games: choosing any of them
    /// makes the engine use Struggle.
    func moveGrid(state: BattleState) -> some View {
        LazyVGrid(columns: GridLayout.two.layout, spacing: GridLayout.two.spacing) {
            if state.player.isOutOfPP, let struggle = viewModel.stage.struggle, let spent = viewModel.stage.moves.first {
                moveButton(showing: struggle, ppLeft: nil, using: spent)
            } else {
                ForEach(viewModel.stage.moves, id: \.name) { move in
                    let hasPP = state.player.hasPP(for: move)
                    moveButton(showing: move, ppLeft: state.player.ppLeft[move.name], using: move)
                        .disabled(!hasPP)
                        .opacity(hasPP ? 1 : Opacity.disabled)
                }
            }
        }
    }

    func moveButton(showing shown: Move, ppLeft: Int?, using move: Move) -> some View {
        Button {
            Task { await viewModel.perform(.move(move)) }
        } label: {
            // Struggle is typeless: no effectiveness to show.
            let effectiveness = shown.name == MoveSnapshot.struggle.name ? nil : viewModel.stage.effectiveness(for: shown)
            MoveCell(move: shown, mode: .battle(ppLeft: ppLeft), effectiveness: effectiveness)
                .equatable()
        }
        .sensoryFeedback(.impact(weight: .light), trigger: viewModel.stage.isResolvingTurn)
    }
}
