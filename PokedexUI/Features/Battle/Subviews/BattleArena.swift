import SwiftUI
import PokeBattleKit

/// Opponent and player rows (HP card + sprite). Its own view so per-frame
/// animator cues invalidate only the arena, not the log feed or move grid.
struct BattleArena: View {
    let state: BattleState
    let animator: BattleAnimator
    let winner: Side?
    /// The level the player's Pokémon has grown to after the battle, if it
    /// has.
    var playerLevel: Int?
    /// Each sprite's frame on the battle screen, for aiming thrown items.
    @Binding var spriteFrames: [Side: CGRect]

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
            popup: cues.popup,
            popupTick: cues.popupTick,
            damageFlashColor: cues.damageFlashColor,
            damageFlashTick: cues.damageFlashTick,
            flashColor: cues.flashColor,
            flashTick: cues.flashTick,
            itemTick: cues.itemTick,
            isCaptured: animator.capturedSide == side,
            isWinner: winner == side,
            timing: animator.timing
        )
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named(BattleScreen.space))
        } action: { frame in
            spriteFrames[side] = frame
        }
    }

    func hpCard(_ c: Combatant, side: Side) -> some View {
        VStack(alignment: side == .opponent ? .leading : .trailing, spacing: DesignKit.Spacing.Primitive.s8) {
            if side == .opponent {
                typeChips(c.typeNames)
            }
            HPCard(
                name: c.name,
                level: side == .player ? playerLevel ?? c.level : c.level,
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

/// The battle screen's coordinate space, which sprite and bag frames are
/// measured in and thrown items are drawn in.
enum BattleScreen {
    static let space = "battleScreen"
}
