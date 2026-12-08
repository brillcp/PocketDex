import SwiftUI
import SwiftData
import PokeBattleKit

/// Gameboy-styled turn-based battle screen.
///
/// Shared by single-player (`BattleViewModel`, AI opponent) and multiplayer
/// (`MultiplayerBattleViewModel`, remote peer): both conform to
/// `BattleViewModelProtocol`, so this view only renders state, the log, and
/// animator cues and forwards move taps and items picked from the bag.
///
/// High-frequency animator reads are pushed down into `BattleArena` and
/// `BattleFeedbackModifier`, so this body only re-evaluates for turn-level
/// changes (state, log, winner, resolving flag).
struct BattleView<ViewModel: BattleViewModelProtocol>: View {
    @Query private var savedBag: [BagItem]
    @State private var showsBag = false
    @State var viewModel: ViewModel

    var body: some View {
        content
            .applyPokedexStyling(
                title: "battle.title \(viewModel.playerName) \(viewModel.opponentName)",
                navColor: .darkGrey
            )
            .foregroundStyle(.white)
            .task { await viewModel.prepare() }
            .battleFeedback(animator: viewModel.animator)
            .sheet(isPresented: $showsBag) {
                if let player = viewModel.state?.player {
                    BattleBagSheet(bag: viewModel.playerBag, usesLeft: viewModel.itemUsesLeft, combatant: player, onUse: use)
                }
            }
            .sensoryFeedback(trigger: viewModel.winner) { _, new in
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
        if let error = viewModel.errorMessage {
            Text(error)
                .foregroundStyle(.secondary)
                .font(.pixel14)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(DesignKit.Spacing.Primitive.s16)
                .lineHeight(.loose)
        } else if let state = viewModel.state {
            battleLayout(state: state)
        }
    }

    func battleLayout(state: BattleState) -> some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s0) {
            Spacer()
            BattleArena(
                state: state,
                animator: viewModel.animator,
                winner: viewModel.winner
            )
            .padding(.horizontal, DesignKit.Spacing.Primitive.s16)
            BattleLogFeed(log: viewModel.log)
                .padding(.horizontal, DesignKit.Spacing.Primitive.s16)
            HStack(spacing: GridLayout.two.spacing) {
                moveGrid(state: state)
                    .frame(maxWidth: .infinity)
                if viewModel.winner == nil, !savedBag.isEmpty {
                    bagColumn
                }
            }
            // As tall as the move grid, so the bag column can match it; the
            // grid itself still takes all the width left of the bag.
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .overlay {
                if viewModel.canRestart {
                    SecondaryCapsuleButton(icon: "arrowshape.turn.up.left.fill", title: "battle.rematch", color: .white) {
                        Task { await viewModel.restart() }
                    }
                    .transition(.offset(y: DesignKit.Spacing.Primitive.s16).combined(with: .blurReplace))
                }
            }
            .animation(DesignKit.Animation.Primitive.bouncy25, value: viewModel.canRestart)
        }
        .frame(maxHeight: .infinity)
        .padding(.bottom)
    }

    /// Narrow column right of the moves, as tall as both rows: the bag
    /// icon over how many items may still be used this battle.
    var bagColumn: some View {
        Button(action: showBag) {
            VStack(spacing: DesignKit.Spacing.Primitive.s8) {
                Image(systemName: MyBag.icon)
                    .font(.system(size: 20))
                if let left = viewModel.itemUsesLeft {
                    Text("\(left)")
                        .font(.pixel12)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(left)))
                }
            }
            .frame(width: 64)
            .frame(maxHeight: .infinity)
            .background(Color.cardBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(MyBag.title))
        .disabled(!viewModel.canUseItem)
        .opacity(viewModel.canUseItem ? 1 : Opacity.disabled)
        .animation(DesignKit.Animation.Primitive.easeInOut20, value: viewModel.canUseItem)
        .animation(DesignKit.Animation.Primitive.easeInOut20, value: viewModel.itemUsesLeft)
    }

    func showBag() {
        showsBag = true
    }

    func use(_ item: BattleItem) {
        showsBag = false
        Task { await viewModel.use(item) }
    }

    /// `MoveCell` is equatable, so only the enabled/disabled change during a
    /// turn re-renders the cells.
    func moveGrid(state: BattleState) -> some View {
        let disabled = !viewModel.canSelectMove
        return LazyVGrid(columns: GridLayout.two.layout, spacing: GridLayout.two.spacing) {
            ForEach(viewModel.displayMoves, id: \.name) { move in
                Button {
                    Task { await viewModel.submit(move) }
                } label: {
                    MoveCell(move: move, mode: .battle, effectiveness: viewModel.effectiveness(for: move))
                        .equatable()
                }
                .disabled(disabled)
                .sensoryFeedback(.impact(weight: .light), trigger: viewModel.isResolvingTurn)
            }
        }
        .disabled(disabled)
        .opacity(disabled ? Opacity.disabled : 1)
        .animation(DesignKit.Animation.Primitive.easeInOut20, value: disabled)
    }
}

/// Opponent and player rows (HP card + sprite). Its own view so per-frame
/// animator cues invalidate only the arena, not the log feed or move grid.
private struct BattleArena: View {
    let state: BattleState
    let animator: BattleAnimator
    let winner: Side?

    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s40) {
            HStack(alignment: .top, spacing: DesignKit.Spacing.Primitive.s16) {
                hpCard(state.opponent, side: .opponent)
                sprite(url: state.opponent.frontSpriteURL, side: .opponent)
            }
            HStack(spacing: DesignKit.Spacing.Primitive.s16) {
                sprite(url: playerSpriteURL, side: .player)
                hpCard(state.player, side: .player)
            }
        }
    }
}

// MARK: - Private
private extension BattleArena {
    var playerSpriteURL: String? {
        if winner == .player {
            return state.player.frontSpriteURL
        }
        return state.player.backSpriteURL ?? state.player.frontSpriteURL
    }

    func sprite(url: String?, side: Side) -> some View {
        let cues = animator.cues(for: side)
        return BattlerSprite(
            url: url,
            side: side,
            isAttacking: animator.attackingSide == side,
            isFainted: animator.faintedSide == side,
            hasEntered: animator.hasEntered,
            shakeTick: cues.shakeTick,
            damageAmount: cues.damageAmount,
            damageTick: cues.damageTick,
            isWinner: winner == side
        )
    }

    func hpCard(_ c: Combatant, side: Side) -> some View {
        VStack(alignment: side == .opponent ? .leading : .trailing, spacing: DesignKit.Spacing.Primitive.s8) {
            if side == .opponent {
                typeChips(c.typeNames)
            }
            HPCard(
                name: c.name,
                level: c.level,
                currentHP: c.currentHP,
                maxHP: c.maxHP,
                status: c.status
            )
            .equatable()
            if side == .player {
                typeChips(c.typeNames)
            }
        }
    }

    func typeChips(_ types: [String]) -> some View {
        HStack {
            ForEach(types, id: \.self) { type in
                Chip.type(type)
            }
        }
    }
}

/// Haptics driven by animator ticks. Reading the ticks here keeps them out
/// of `BattleView`'s body, so a tick doesn't re-evaluate the whole screen.
private struct BattleFeedbackModifier: ViewModifier {
    let animator: BattleAnimator

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(.impact(weight: .medium), trigger: animator.attackTick)
            .sensoryFeedback(.success, trigger: animator.opponentCues.shakeTick)
            .sensoryFeedback(.error, trigger: animator.playerCues.shakeTick)
    }
}

private extension View {
    func battleFeedback(animator: BattleAnimator) -> some View {
        modifier(BattleFeedbackModifier(animator: animator))
    }
}
