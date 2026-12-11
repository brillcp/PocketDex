import SwiftUI

/// Sprite-over-name grid cell used in search, my team, type lists, and
/// opponent picker grids. Reads only the passed-in model, so a cell
/// re-renders only when that Pokémon's own properties change.
struct PokemonSpriteCard: View, Equatable {
    let pokemon: Pokemon

    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s12) {
            SpriteImage(url: pokemon.frontSprite)
                .frame(height: 92)
            Text(pokemon.name)
                .font(.pixel12)
                .lineLimit(1)
            HStack {
                ForEach(pokemon.types) { type in
                    Chip.type(type)
                }
            }
        }
        .padding(DesignKit.Spacing.Primitive.s16)
        .frame(maxWidth: .infinity)
        .background(Color.cardBackground)
        .foregroundStyle(.white)
    }
}

/// `PokemonSpriteCard` while its Pokémon loads: the same size, with blocks
/// where the sprite, name and types go, pulsing.
struct PokemonSpriteCardSkeleton: View {
    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s12) {
            block
                .frame(width: 92, height: 92)
            Text(verbatim: "Placeholder")
                .font(.pixel12)
                .hidden()
                .overlay(block)
            HStack {
                Chip.type("normal")
                    .hidden()
                    .overlay(block)
                Chip.type("normal")
                    .hidden()
                    .overlay(block)
            }
        }
        .padding(DesignKit.Spacing.Primitive.s16)
        .frame(maxWidth: .infinity)
        .background(Color.cardBackground)
        .phaseAnimator([false, true]) { content, isDimmed in
            content.opacity(isDimmed ? Opacity.disabled : 1)
        } animation: { _ in
            .easeInOut(duration: 0.8)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Private
private extension PokemonSpriteCardSkeleton {
    var block: some View {
        Rectangle()
            .fill(.quinary)
    }
}
