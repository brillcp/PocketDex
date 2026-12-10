import SwiftUI

/// Generic Pokemon grid. Callers provide column layout and cell content
/// via `@ViewBuilder`. Handles only scrolling and layout; navigation,
/// search, and loading overlays are the caller's responsibility.
///
/// Rows are identified by Pokémon id, so re-sorting or filtering animates
/// cells to new positions instead of rebuilding them, and zoom transitions
/// can find their source cell. One haptic trigger for the whole grid (via a
/// simultaneous tap gesture) avoids attaching `.sensoryFeedback` to every
/// cell.
struct PokemonGrid<Cell: View>: View {
    let pokemon: [Pokemon]
    var grid: GridLayout = .three
    var contentPadding: EdgeInsets = .init()
    @ViewBuilder let cell: (Pokemon) -> Cell

    @State private var tapTrigger = false

    init(
        pokemon: [Pokemon],
        grid: GridLayout = .three,
        contentPadding: EdgeInsets = .init(),
        @ViewBuilder cell: @escaping (Pokemon) -> Cell
    ) {
        self.pokemon = pokemon
        self.grid = grid
        self.contentPadding = contentPadding
        self.cell = cell
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: grid.layout, spacing: grid.spacing) {
                ForEach(pokemon, id: \.id) { pokemon in
                    cell(pokemon)
                        .simultaneousGesture(TapGesture().onEnded { tapTrigger.toggle() })
                }
            }
            .padding(contentPadding)
        }
        .scrollClipDisabled()
        .scrollIndicators(.hidden)
        .sensoryFeedback(.impact(weight: .light), trigger: tapTrigger)
    }
}

/// Tappable grid of Pokémon cards, used by favorites: each cell is a
/// `PokemonSpriteCard` that zooms into its page when given a namespace.
struct PokemonPickerGrid: View {
    let pokemon: [Pokemon]
    var namespace: Namespace.ID?
    let onSelect: (Pokemon) -> Void

    var body: some View {
        PokemonGrid(pokemon: pokemon) { pokemon in
            Button {
                onSelect(pokemon)
            } label: {
                PokemonSpriteCard(pokemon: pokemon)
                    .applyTransitionSource(id: pokemon.id, namespace: namespace)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Helpers
extension View {
    @ViewBuilder
    func applyTransitionSource(id: Int, namespace: Namespace.ID?) -> some View {
        if let namespace {
            self.matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }
}
