import SwiftUI
import PokeBattleKit

/// The item in flight, or the Poké Ball resting where the opponent was.
/// Its own view, so animator reads for throws don't re-render the screen.
struct ThrownItemLayer: View {
    /// How far off a sprite an item without a bag button starts.
    private static let tossDistance: CGFloat = 120

    let animator: BattleAnimator
    let spriteFrames: [Side: CGRect]
    let bagFrame: CGRect?

    var body: some View {
        if let thrown = animator.thrownItem, let target = spriteFrames[thrown.to] {
            ThrownItemView(
                itemName: thrown.itemName,
                start: start(for: thrown, target: target),
                end: CGPoint(x: target.midX, y: target.midY),
                shakeTick: animator.ballShakeTick,
                timing: animator.timing
            )
            .id(thrown.id)
            .transition(.opacity)
        }
    }

    /// Where a throw starts: from the thrower's sprite when it's thrown at
    /// the other side (a Poké Ball); from the bag button for the player's
    /// own items; tossed in from above for the opponent's own items, which
    /// have no bag on screen.
    private func start(for thrown: ThrownItem, target: CGRect) -> CGPoint {
        if thrown.from != thrown.to, let from = spriteFrames[thrown.from] {
            return CGPoint(x: from.midX, y: from.minY)
        }
        if thrown.from == .player, let bagFrame {
            return CGPoint(x: bagFrame.midX, y: bagFrame.midY)
        }
        return thrown.to == .player
            ? CGPoint(x: target.minX, y: target.maxY + Self.tossDistance)
            : CGPoint(x: target.maxX, y: target.minY - Self.tossDistance)
    }
}

/// A thrown item's sprite: flies from `start` to `end` on an arc,
/// spinning once, then (a Poké Ball) wobbles on each `shakeTick` bump.
private struct ThrownItemView: View {
    @State private var progress: CGFloat = 0
    private static let size: CGFloat = 36

    let itemName: String
    let start: CGPoint
    let end: CGPoint
    let shakeTick: Int
    let timing: BattleTiming

    var body: some View {
        ItemImage(itemName: itemName, style: .plain)
            .frame(width: Self.size, height: Self.size)
            .keyframeAnimator(initialValue: 0.0, trigger: shakeTick) { content, angle in
                content.rotationEffect(.degrees(angle), anchor: .center)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(-25, duration: 0.1)
                    CubicKeyframe(25, duration: 0.15)
                    CubicKeyframe(-12, duration: 0.1)
                    CubicKeyframe(0, duration: 0.1)
                }
            }
            .modifier(ArcThrowEffect(progress: progress, start: start, end: end))
            .task { await launch() }
    }

    /// Waits a frame so the item is first drawn at the start of the arc,
    /// then flies it, in `timing.throwFlight` like the animator waits for. Animating straight from `onAppear` can be folded into the
    /// insertion, which drew it already at the end.
    private func launch() async {
        try? await Task.sleep(for: timing.frame)
        withAnimation(.easeOut(duration: timing.throwFlight.seconds)) {
            progress = 1
        }
    }
}

/// Places a view along an arc from `start` to `end` (in its container's
/// top-leading space) at `progress` 0...1, spinning it once on the way.
@Animatable
private struct ArcThrowEffect: GeometryEffect {
    var progress: CGFloat
    @AnimatableIgnored var start: CGPoint
    @AnimatableIgnored var end: CGPoint
    @AnimatableIgnored var arcHeight: CGFloat = 90

    func effectValue(size: CGSize) -> ProjectionTransform {
        let x = start.x + (end.x - start.x) * progress
        let y = start.y + (end.y - start.y) * progress - sin(progress * .pi) * arcHeight
        let transform = CGAffineTransform(translationX: x - size.width / 2, y: y - size.height / 2)
            .translatedBy(x: size.width / 2, y: size.height / 2)
            .rotated(by: progress * .pi * 2)
            .translatedBy(x: -size.width / 2, y: -size.height / 2)
        return ProjectionTransform(transform)
    }
}
