import Foundation
import Observation

/// Drives `StarterPickView`: picking the player's first Pokémon, the first
/// time the app opens. Choosing one adds it at `level` through the store,
/// which also marks its species caught.
@MainActor
@Observable
final class StarterPickViewModel {
    private let store: any OwnedPokemonStoring

    /// The level a starter begins at.
    nonisolated static let level = 5

    /// The starter picked but not yet confirmed.
    var selected: Pokemon?

    init(store: any OwnedPokemonStoring) {
        self.store = store
    }
}

// MARK: - Public functions

extension StarterPickViewModel {
    /// Picks `pokemon`, in place of any earlier pick.
    func select(_ pokemon: Pokemon) {
        selected = pokemon
    }

    /// Makes the picked Pokémon the player's first. Does nothing without a
    /// pick, or once the player owns a Pokémon.
    func confirm() {
        guard let selected, store.ownedPokemon().isEmpty else { return }
        store.addPokemon(selected, level: Self.level)
    }
}
