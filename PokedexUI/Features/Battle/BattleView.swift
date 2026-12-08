import SwiftUI
import SwiftData
import PokeBattleKit

/// Gameboy-styled turn-based battle screen.
///
/// Shared by single-player (`BattleViewModel`, AI opponent) and multiplayer
/// (`MultiplayerBattleViewModel`, remote peer): both conform to
/// `BattleViewModelProtocol`, so this view renders the view model's
/// `BattleStage` (state, log, animator cues) and forwards move taps and
/// items picked from the bag. A battle that supports a rematch passes
/// `rematch` too.
///
/// High-frequency animator reads are pushed down into `BattleArena`,
/// `ThrownItemLayer` and the battle haptics (`battleFeedback`), each in
/// `Subviews/`, so this body only re-evaluates for turn-level changes
/// (state, log, winner, resolving flag).
struct BattleView<ViewModel: BattleViewModelProtocol>: View {
    @Query private var savedBag: [BagItem]
    @State private var showsBag = false
    /// Where each sprite and the bag button sit on screen, for aiming
    /// thrown items.
    @State private var spriteFrames: [Side: CGRect] = [:]
    @State private var bagFrame: CGRect?
    @State var viewModel: ViewModel
    /// Offers a rematch once the battle is over; `nil` for battles that
    /// can't have one (a battle between two devices).
    var rematch: (any BattleRematching)?

    var body: some View {
        content
            .applyPokedexStyling(
                title: "battle.title \(viewModel.stage.playerName) \(viewModel.stage.opponentName)",
                navColor: .darkGrey
            )
            .foregroundStyle(.white)
            // No switching tabs mid-battle (e.g. to add items to the bag).
            .toolbarVisibility(.hidden, for: .tabBar)
            .task { await viewModel.prepare() }
            .battleFeedback(animator: viewModel.stage.animator)
            .sheet(isPresented: $showsBag) {
                if let state = viewModel.stage.state {
                    BattleBagSheet(state: state, onUse: use)
                }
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
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .overlay {
                if canRestart {
                    SecondaryCapsuleButton(icon: "arrowshape.turn.up.left.fill", title: "battle.rematch", color: .white, action: restart)
                        .transition(.offset(y: DesignKit.Spacing.Primitive.s16).combined(with: .blurReplace))
                }
            }
            .animation(DesignKit.Animation.Primitive.bouncy25, value: canRestart)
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
        .disabled(!viewModel.canUseItem)
        .opacity(viewModel.canUseItem ? 1 : Opacity.disabled)
        .animation(DesignKit.Animation.Primitive.easeInOut20, value: viewModel.canUseItem)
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

    func showBag() {
        showsBag = true
    }

    func use(_ item: BattleItem) {
        showsBag = false
        Task { await viewModel.perform(.item(item)) }
    }

    /// `MoveCell` is equatable, so only the enabled/disabled change during a
    /// turn re-renders the cells.
    func moveGrid(state: BattleState) -> some View {
        let disabled = !viewModel.canAct
        return LazyVGrid(columns: GridLayout.two.layout, spacing: GridLayout.two.spacing) {
            ForEach(viewModel.stage.moves, id: \.name) { move in
                Button {
                    Task { await viewModel.perform(.move(move)) }
                } label: {
                    MoveCell(move: move, mode: .battle, effectiveness: viewModel.stage.effectiveness(for: move))
                        .equatable()
                }
                .disabled(disabled)
                .sensoryFeedback(.impact(weight: .light), trigger: viewModel.stage.isResolvingTurn)
            }
        }
        .disabled(disabled)
        .opacity(disabled ? Opacity.disabled : 1)
        .animation(DesignKit.Animation.Primitive.easeInOut20, value: disabled)
    }
}
