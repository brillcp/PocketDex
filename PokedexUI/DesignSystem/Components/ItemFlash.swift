import SwiftUI

extension View {
    /// Flashes white twice each time `trigger` changes: an item landed on
    /// it. Used on a battler's sprite and on a team member's.
    func itemFlash(trigger: Int) -> some View {
        keyframeAnimator(initialValue: 0.0, trigger: trigger) { content, amount in
            content.brightness(amount)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(1, duration: 0.1)
                CubicKeyframe(0, duration: 0.12)
                CubicKeyframe(1, duration: 0.1)
                CubicKeyframe(0, duration: 0.12)
            }
        }
    }
}
