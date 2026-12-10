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

/// Searchable Pokemon grid used by the multiplayer fighter picker and
/// favorites. Wraps `PokemonGrid` with a toolbar search bar and
/// haystack-based filtering.
///
/// Callers that manage their own search (e.g. SearchView) should use
/// `PokemonGrid` directly instead.
///
/// Unlike the Search tab, the haystacks here are built on the main actor on
/// first appear, as a one-time pass over the models already passed in
/// (later keystrokes only run substring checks against it).
struct PokemonPickerGrid: View {
    let pokemon: [Pokemon]
    var namespace: Namespace.ID?
    /// Adds the toolbar search field. Off for short lists like favorites.
    var isSearchable = true
    let onSelect: (Pokemon) -> Void

    @State private var searchText = ""
    @State private var haystacks: [Int: String] = [:]
    @State private var filtered: [Pokemon]?

    init(
        pokemon: [Pokemon],
        namespace: Namespace.ID? = nil,
        isSearchable: Bool = true,
        onSelect: @escaping (Pokemon) -> Void
    ) {
        self.pokemon = pokemon
        self.namespace = namespace
        self.isSearchable = isSearchable
        self.onSelect = onSelect
    }

    var body: some View {
        PokemonGrid(pokemon: filtered ?? pokemon) { pokemon in
            Button {
                onSelect(pokemon)
            } label: {
                PokemonSpriteCard(pokemon: pokemon)
                    .applyTransitionSource(id: pokemon.id, namespace: namespace)
            }
            .buttonStyle(.plain)
        }
        .modifier(PickerSearch(isEnabled: isSearchable, text: $searchText))
        .onAppear(perform: buildIndex)
        .onChange(of: searchText, updateFiltered)
        // New rows (favorite edits, the first-launch import) while a search
        // is showing: index them and re-filter, so results aren't stale.
        .onChange(of: pokemon.map(\.id)) {
            buildIndex()
            updateFiltered()
        }
    }
}

// MARK: - Private
private extension PokemonPickerGrid {
    func updateFiltered() {
        let terms = searchText
            .split(whereSeparator: \.isWhitespace)
            .map { $0.normalize }
            .filter { !$0.isEmpty }
        guard !terms.isEmpty else {
            filtered = nil
            return
        }
        filtered = pokemon.filter { pokemon in
            let haystack = haystacks[pokemon.id] ?? Pokemon.searchHaystack(for: pokemon)
            return terms.allSatisfy { haystack.contains($0) }
        }
    }

    /// Indexes any Pokémon not indexed yet.
    func buildIndex() {
        var built = haystacks
        for entry in pokemon where built[entry.id] == nil {
            built[entry.id] = Pokemon.searchHaystack(for: entry)
        }
        if built.count != haystacks.count { haystacks = built }
    }
}

/// The picker's toolbar search field, when enabled.
private struct PickerSearch: ViewModifier {
    let isEnabled: Bool
    @Binding var text: String

    func body(content: Content) -> some View {
        if isEnabled {
            content
                .searchable(text: $text, placement: .toolbarPrincipal)
                .scrollDismissesKeyboard(.immediately)
        } else {
            content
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
