import SwiftUI
import PokeBattleKit

/// One combatant's animated sprite with lunge, shake, faint, item flash,
/// status flash, capture, and victory effects, and the labels that float
/// up from it (damage, heals, stat changes).
///
/// Takes plain values (not the animator) so it only re-renders when its
/// own side's cues change.
struct BattlerSprite: View {
    let url: String?
    let side: Side
    let isAttacking: Bool
    let isFainted: Bool
    let hasEntered: Bool
    let shakeTick: Int
    let popup: SpritePopup?
    let popupTick: Int
    /// Flashed once per `damageFlashTick`: it lost HP.
    let damageFlashColor: Color?
    let damageFlashTick: Int
    /// Flashed twice per `flashTick`, in a status's color.
    let flashColor: Color?
    let flashTick: Int
    /// Flashes the sprite white once per bump: an item landed on it.
    let itemTick: Int
    /// Pulled into a Poké Ball: shrunk away until it breaks free.
    let isCaptured: Bool
    /// Dances, rocking side to side, once it has won.
    let isWinner: Bool
    /// Fainting and capture take as long as the animator waits for them.
    let timing: BattleTiming

    @State private var celebratingTilt: Double = 0

    var body: some View {
        SpriteImage(url: url)
            .frame(width: 160, height: 148)
        .modifier(ShakeEffect(progress: CGFloat(shakeTick)))
        .rotationEffect(.degrees(celebratingTilt))
        .keyframeAnimator(initialValue: 0.0, trigger: itemTick) { content, amount in
            content.brightness(amount)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(1, duration: 0.1)
                CubicKeyframe(0, duration: 0.12)
                CubicKeyframe(1, duration: 0.1)
                CubicKeyframe(0, duration: 0.12)
            }
        }
        .keyframeAnimator(initialValue: 0.0, trigger: damageFlashTick) { [damageFlashColor] content, amount in
            content.colorMultiply(.white.mix(with: damageFlashColor ?? Color.pokedexRed, by: amount))
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(1, duration: 0.1)
                CubicKeyframe(0, duration: 0.2)
            }
        }
        .keyframeAnimator(initialValue: 0.0, trigger: flashTick) { [flashColor] content, amount in
            content.colorMultiply(.white.mix(with: flashColor ?? .white, by: amount))
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(1, duration: 0.12)
                CubicKeyframe(0, duration: 0.12)
                CubicKeyframe(1, duration: 0.12)
                CubicKeyframe(0, duration: 0.18)
            }
        }
        .brightness(isCaptured ? 1 : 0)
        .scaleEffect(isCaptured ? 0.1 : 1)
        .offset(
            x: lungeOffset.width + entryOffset,
            y: lungeOffset.height
        )
        .opacity(isFainted || isCaptured ? 0 : 1)
        .overlay(alignment: .top) { floatingLabel }
        .animation(DesignKit.Animation.Primitive.spring35d50, value: shakeTick)
        .animation(.easeOut(duration: timing.faint.seconds), value: isFainted)
        .animation(.easeOut(duration: (isCaptured ? timing.capture : timing.breakFree).seconds), value: isCaptured)
        .onChange(of: isWinner) { _, newValue in
            if newValue {
                withAnimation(DesignKit.Animation.Primitive.bouncy35.repeatForever(autoreverses: true)) {
                    celebratingTilt = 10
                }
            } else {
                withAnimation(DesignKit.Animation.Primitive.default) { celebratingTilt = 0 }
            }
        }
    }
}

// MARK: - Private
private extension BattlerSprite {
    /// Off-screen toward the owner's edge before entrance and after fainting.
    var entryOffset: CGFloat {
        if isFainted {
            return side == .player ? -200 : 200
        }
        return hasEntered ? 0 : (side == .player ? -200 : 200)
    }

    var lungeOffset: CGSize {
        guard isAttacking else { return .zero }
        return side == .player
            ? CGSize(width: 20, height: -10)
            : CGSize(width: -20, height: 10)
    }

    @ViewBuilder
    var floatingLabel: some View {
        if let popup, popupTick > 0 {
            FloatingValuePopup(text: popup.text, color: popup.color)
                .id(popupTick)
        }
    }
}
