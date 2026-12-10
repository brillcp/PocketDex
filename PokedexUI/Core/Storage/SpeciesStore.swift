import Foundation
import SwiftData

/// Finds species in the Pokédex.
@MainActor
protocol SpeciesLookup {
    /// Every species, by Pokédex number; empty before the import.
    func allSpecies() -> [Pokemon]
    /// The Pokédex species named `name` (PokeAPI's lowercase name), or
    /// `nil` if the Pokédex doesn't have it.
    func species(named name: String) -> Pokemon?
    /// The Pokédex species with `id`, or `nil` if the Pokédex doesn't have
    /// it.
    func species(id: Int) -> Pokemon?
    /// Whether the species with `id` has been caught.
    func isCaught(_ id: Int) -> Bool
}

/// The player's favorite species, kept between launches.
@MainActor
protocol FavoritesStoring {
    /// Whether the species with `id` is a favorite.
    func isFavorite(_ id: Int) -> Bool
    /// Stars the species with `id`, or unstars it. Returns whether it's a
    /// favorite now.
    @discardableResult
    func toggleFavorite(_ id: Int) -> Bool
}

/// `SpeciesLookup` and `FavoritesStoring` on the app's SwiftData store,
/// through the main context: the Pokédex's `Pokemon` rows and their
/// `isFavorite` and `isCaught` flags.
@MainActor
struct SpeciesStore: SpeciesLookup, FavoritesStoring {
    let modelContext: ModelContext

    func allSpecies() -> [Pokemon] {
        (try? modelContext.fetch(FetchDescriptor<Pokemon>(sortBy: [SortDescriptor(\.id)]))) ?? []
    }

    func species(named name: String) -> Pokemon? {
        let descriptor = FetchDescriptor<Pokemon>(predicate: #Predicate { $0.name == name })
        return try? modelContext.fetch(descriptor).first
    }

    /// Re-fetched by id each time rather than held on to.
    func species(id: Int) -> Pokemon? {
        let descriptor = FetchDescriptor<Pokemon>(predicate: #Predicate { $0.id == id })
        return try? modelContext.fetch(descriptor).first
    }

    func isCaught(_ id: Int) -> Bool {
        species(id: id)?.isCaught ?? false
    }

    func isFavorite(_ id: Int) -> Bool {
        species(id: id)?.isFavorite ?? false
    }

    @discardableResult
    func toggleFavorite(_ id: Int) -> Bool {
        guard let species = species(id: id) else { return false }
        species.isFavorite.toggle()
        try? modelContext.save()
        return species.isFavorite
    }
}
