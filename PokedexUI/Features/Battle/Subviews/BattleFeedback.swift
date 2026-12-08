import SwiftUI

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

extension View {
    /// Haptics for attacks and hits, read from `animator`.
    func battleFeedback(animator: BattleAnimator) -> some View {
        modifier(BattleFeedbackModifier(animator: animator))
    }
}
