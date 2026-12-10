import SwiftUI
import SwiftData

/// "Favorites" title and symbol, shared by the My team toolbar button, this
/// screen and the star on a species page.
enum Favorites {
    static var title: LocalizedStringKey { "favorites.title" }
    static let icon = "star.fill"
}

/// Starred species, pushed from the My team toolbar. A favorite is any
/// species, owned or not: Mewtwo can be a favorite long before it's
/// caught. The `@Query` keeps the grid live, so unstarring one in its
/// pushed page removes its cell on return. Pushed rather than a sheet so
/// the zoom into a species page works.
struct FavoritesView: View {
    @Namespace private var namespace
    @Query(filter: #Predicate<Pokemon> { $0.isFavorite }, sort: \.id)
    private var favorites: [Pokemon]
    @State private var selectedPokemon: Pokemon?

    var body: some View {
        PokemonPickerGrid(
            pokemon: favorites,
            namespace: namespace,
            isSearchable: false
        ) { pokemon in
            selectedPokemon = pokemon
        }
        .background {
            if favorites.isEmpty {
                Text("favorites.empty")
                    .foregroundStyle(.secondary)
                    .font(.pixel14)
            }
        }
        .applyPokedexStyling(title: Favorites.title, navColor: .darkGrey)
        .pokemonDetailDestination(item: $selectedPokemon, zoomIn: namespace)
    }
}
