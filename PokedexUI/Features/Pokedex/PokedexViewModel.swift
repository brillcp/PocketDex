import Foundation
import SwiftUI

/// Drives the pokedex grid: the Pokémon, their sort and the grid layout.
///
/// Reads the species through `SpeciesLookup` on the main context; the
/// repository only writes to the store in the background and reports
/// progress, so no model objects cross actors.
@MainActor
@Observable
final class PokedexViewModel {
    private let repository: any PokedexImporting
    private let species: any SpeciesLookup

    /// All fetched Pokemon for the grid.
    var pokemon: [Pokemon] = [] { didSet { recomputeSortedPokemon() } }
    /// `true` while fetching is in-flight.
    var isLoading: Bool = false
    /// 0...1 progress during first-load API fetch.
    var loadingProgress: Double = 0
    /// `true` when the first-load fetch failed (usually no connection) and
    /// nothing is stored yet; the grid offers a retry.
    var loadFailed = false
    /// Currently selected tab in the parent `TabView`.
    var selectedTab: Tabs = .pokedex
    /// Current pokedex grid layout (3 cols vs 4 cols).
    var grid: GridLayout = .three
    /// Active sort applied to the pokemon array.
    var sortType: SortType = .number { didSet { recomputeSortedPokemon() } }
    /// Ascending or descending.
    var sortDirection: SortDirection = .ascending { didSet { recomputeSortedPokemon() } }
    /// Cached derived collection, recomputed only when an input changes so
    /// views that read it don't re-sort on every body evaluation.
    private(set) var sortedPokemon: [Pokemon] = []

    init(species: any SpeciesLookup, repository: any PokedexImporting) {
        self.repository = repository
        self.species = species
    }
}

// MARK: - Public functions

extension PokedexViewModel {
    /// Sort type projection that also resets `sortDirection` to the new
    /// type's default, so pickers can bind to it with a key path.
    var sortTypeResettingDirection: SortType {
        get { sortType }
        set {
            sortType = newValue
            sortDirection = newValue.defaultDirection
        }
    }
}

extension PokedexViewModel {
    /// Load all Pokemon: cache first, then network if needed. Then the
    /// items, in the background: the shop needs their prices wherever it's
    /// used, not only once the Items tab has been opened.
    func requestPokemon() async {
        guard !isLoading else { return }

        // Fast path: the store is already populated from a previous launch.
        let stored = species.allSpecies()
        if !stored.isEmpty {
            pokemon = stored
            loadItemsInBackground()
            return
        }

        isLoading = true
        defer { isLoading = false }
        loadingProgress = 0
        loadFailed = false

        do {
            // Download, decode, and import all run in `PokedexRepository` off the
            // main actor; only throttled progress hops back here.
            try await repository.loadPokemonIfNeeded { [weak self] fraction in
                await self?.setProgress(fraction)
            }
            pokemon = species.allSpecies()
            loadItemsInBackground()
        } catch {
            loadFailed = true
            #if DEBUG
            print("PokedexViewModel: fetch failed: \(error)")
            #endif
        }
    }
}

// MARK: - Private
private extension PokedexViewModel {
    func recomputeSortedPokemon() {
        sortedPokemon = pokemon.sorted(by: sortType.comparator(direction: sortDirection))
    }

    /// Starts the item import, if one is needed, without waiting for it. A
    /// failure is left for the Items tab, which retries and shows it.
    func loadItemsInBackground() {
        let repository = repository
        Task.detached(priority: .utility) {
            try? await repository.loadItemsIfNeeded()
        }
    }

    func setProgress(_ fraction: Double) {
        loadingProgress = fraction
    }
}
