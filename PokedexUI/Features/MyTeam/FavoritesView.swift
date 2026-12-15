import SwiftUI
import SwiftData

/// "Favorites" title and symbol, shared by the My team toolbar button, this
/// screen and the star on a species page.
enum Favorites {
    static var title: LocalizedStringKey { "favorites.title" }
    static let icon = DesignKit.Icon.favorite
}

/// Starred species, a sheet opened from the My team toolbar. A favorite is any
/// species, owned or not: Mewtwo can be a favorite long before it's caught.
/// Tapping one zooms into its page inside the sheet, and unstarring it there
/// removes its cell on return.
struct FavoritesView: View {
    @Environment(\.dismiss) private var dismiss
    @Namespace private var namespace
    @Query(filter: #Predicate<Pokemon> { $0.isFavorite }, sort: \.id)
    private var favorites: [Pokemon]
    @State private var selectedPokemon: Pokemon?

    var body: some View {
        PokemonPickerGrid(pokemon: favorites, namespace: namespace) { pokemon in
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
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .cancel, action: dismiss.callAsFunction)
            }
        }
        .pokemonDetailDestination(item: $selectedPokemon, zoomIn: namespace)
    }
}
