import SwiftUI
import SwiftData

/// Screens pushed onto the pokedex navigation stack's path. The tab's own
/// screens all go through this one route type: mixing path pushes with an
/// `isPresented` destination froze the app. Screens they open push their
/// own children with item destinations (an evolution's detail, a type
/// list), which is fine.
enum PokedexRoute: Hashable {
    case pokemon(Pokemon)
}

/// Pokedex tab grid. Wraps `PokemonGrid` with color-analyzed cells,
/// navigation destinations, and a loading overlay for first-launch fetch.
struct PokedexGridView: View {
    @Namespace private var namespace
    /// Read so a cell's Poké Ball follows catches and releases.
    @Query private var owned: [OwnedPokemon]

    let pokemon: [Pokemon]
    var grid: GridLayout = .three
    var isLoading: Bool = false
    var loadingProgress: Double = 0
    /// Set when the first load failed: shows a retry instead of an empty grid.
    var onRetry: (() -> Void)? = nil
    /// When set, taps write to this binding instead of pushing the detail
    /// view (used by the side-by-side layout in regular width).
    var selection: Binding<Pokemon?>? = nil

    var body: some View {
        let ownedSpecies = Set(owned.map(\.speciesID))
        PokemonGrid(
            pokemon: pokemon,
            grid: grid,
            contentPadding: .init(top: DesignKit.Spacing.Primitive.s2, leading: DesignKit.Spacing.Primitive.s0, bottom: DesignKit.Spacing.Primitive.s2, trailing: DesignKit.Spacing.Primitive.s0)
        ) { pokemon in
            PokedexGridItem(
                pokemon: pokemon,
                grid: grid,
                namespace: namespace,
                isSelected: selection?.wrappedValue?.id == pokemon.id,
                isOwned: ownedSpecies.contains(pokemon.id),
                selection: selection
            )
        }
        .overlay {
            if isLoading && pokemon.isEmpty {
                IndexingOverlay(progress: loadingProgress)
            } else if let onRetry, pokemon.isEmpty {
                LoadFailedView(title: "pokedex.loadFailed.title", retry: onRetry)
            }
        }
        .navigationDestination(for: PokedexRoute.self) { route in
            switch route {
            case .pokemon(let pokemon):
                PokemonDetailScreen(pokemon: pokemon, zoomNamespace: namespace)
            }
        }
    }
}

/// Full-screen progress overlay shown during first-load API fetch.
private struct IndexingOverlay: View {
    let progress: Double

    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s16) {
            PixelSpinner()
                .opacity(progress >= 1.0 ? 1.0 : 0.0)
            ProgressView(value: progress)
                .tint(.pokedexRed)
                .frame(width: 200)
            Text("pokedex.loading \(progress.formatted(.pixelPercent(rounding: .down)))")
                .font(.pixel14)
                .foregroundStyle(.secondary)
        }
    }
}

/// Single cell in the pokedex grid with sprite and color-tinted background.
private struct PokedexGridItem: View {
    @Environment(\.imageColorAnalyzer) private var imageColorAnalyzer
    @Environment(\.colorScheme) private var colorScheme

    @State private var color: Color?
    @State private var isLight = false
    /// Kept so the background can be recolored when the color scheme changes.
    @State private var spriteImage: UIImage?

    let pokemon: Pokemon
    let grid: GridLayout
    let namespace: Namespace.ID
    var isSelected = false
    /// The player has one of this species now; caught before but released
    /// shows a grey Poké Ball.
    var isOwned = false
    /// Set in regular width: taps select instead of pushing. A binding (not
    /// a closure) so unchanged cells keep equal inputs and skip re-rendering.
    var selection: Binding<Pokemon?>?

    var body: some View {
        if let selection {
            Button { selection.wrappedValue = pokemon } label: { card }
        } else {
            NavigationLink(value: PokedexRoute.pokemon(pokemon)) { card }
        }
    }

    private var card: some View {
        SpriteImage(url: pokemon.frontSprite, style: .plain) { uiImage in
            spriteImage = uiImage
            await resolveColor(from: uiImage)
        }
        .background { color }
        .onChange(of: colorScheme) {
            guard let spriteImage else { return }
            Task { await resolveColor(from: spriteImage) }
        }
        .overlay {
            if grid == .three {
                CardOverlay(
                    id: pokemon.id,
                    name: pokemon.name,
                    isLight: isLight
                )
            }
        }
        .overlay(alignment: .topLeading) {
            if pokemon.isCaught {
                SpriteImage(url: CaughtBadge.spriteURL, style: .plain)
                    .frame(width: DesignKit.Spacing.Primitive.s24, height: DesignKit.Spacing.Primitive.s24)
                    .grayscale(isOwned ? 0 : 1)
                    .opacity(isOwned ? 1 : CaughtBadge.releasedOpacity)
                    .padding(DesignKit.Spacing.Primitive.s4)
            }
        }
        .overlay {
            Rectangle()
                .strokeBorder(.white, lineWidth: 3)
                .opacity(isSelected ? 1 : 0)
        }
        .font(.pixel12)
        .matchedTransitionSource(id: pokemon.id, in: namespace)
    }

    private func resolveColor(from image: UIImage) async {
        guard let resolved = await imageColorAnalyzer.dominantColor(
            for: pokemon.id,
            image: image,
            colorScheme: colorScheme
        ) else { return }
        isLight = resolved.isLight
        withAnimation(DesignKit.Animation.Primitive.easeInOut20) {
            color = resolved
        }
    }
}

/// The Poké Ball shown on a caught Pokémon's cell: in color while the
/// player has one, grey once they've all been released.
enum CaughtBadge {
    static let spriteURL = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/poke-ball.png"
    static let releasedOpacity = 0.6
}

/// Id pill and name overlaid on the sprite cell.
private struct CardOverlay: View {
    let id: Int
    let name: String
    let isLight: Bool

    var body: some View {
        VStack {
            HStack {
                Spacer()
                Text("#\(id)")
            }
            .padding(DesignKit.Spacing.Primitive.s8)
            Spacer()
            Text(name)
        }
        .padding(.bottom, DesignKit.Spacing.Primitive.s12)
        .foregroundStyle(isLight ? Color.darkGrey : .white)
    }
}
