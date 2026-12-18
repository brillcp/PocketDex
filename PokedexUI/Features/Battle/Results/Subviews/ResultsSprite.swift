import SwiftUI

/// The Pokémon's sprite, dancing. It glows white while it evolves, then
/// turns into the new species.
struct ResultsSprite: View {
    private static let size: CGFloat = 200

    let species: Pokemon
    let isEvolving: Bool

    var body: some View {
        SpriteImage(url: species.frontSprite, style: .plain)
            .frame(width: Self.size, height: Self.size)
            .brightness(isEvolving ? 1 : 0)
            .id(species.id)
            .transition(.blurReplace)
            .animation(isEvolving ? .easeInOut(duration: 0.35).repeatForever() : .default, value: isEvolving)
            .phaseAnimator([0.0, 10.0]) { content, tilt in
                content.rotationEffect(.degrees(tilt))
            } animation: { _ in
                DesignKit.Animation.Primitive.bouncy35
            }
    }
}
