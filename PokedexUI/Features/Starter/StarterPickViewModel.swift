import Foundation
import Observation

/// Drives `StarterPickView`: picking the player's first Pokémon, the first
/// time the app opens. Choosing one adds it at `level` through the store,
/// which also marks its species caught, and gives the `StartingKit`.
@MainActor
@Observable
final class StarterPickViewModel {
    private let store: any OwnedPokemonStoring
    private let bag: any BagStoring
    private let wallet: any WalletStoring

    /// The level a starter begins at.
    nonisolated static let level = 5

    /// The starter picked but not yet confirmed.
    var selected: Pokemon?

    init(store: any OwnedPokemonStoring, bag: any BagStoring, wallet: any WalletStoring) {
        self.store = store
        self.bag = bag
        self.wallet = wallet
    }
}

// MARK: - Public functions

extension StarterPickViewModel {
    /// Picks `pokemon`, in place of any earlier pick.
    func select(_ pokemon: Pokemon) {
        selected = pokemon
    }

    /// Makes the picked Pokémon the player's first, with the starting kit.
    /// Does nothing without a pick, or once the player owns a Pokémon.
    func confirm() {
        guard let selected, store.ownedPokemon().isEmpty else { return }
        store.addPokemon(selected, level: Self.level)
        StartingKit.give(to: bag, wallet: wallet)
    }
}

/// The three starters a player picks from: Bulbasaur, Charmander and
/// Squirtle.
enum Starters {
    static let ids = [1, 4, 7]

    /// Matches the starters' Pokédex rows, for a `@Query`.
    static var predicate: Predicate<Pokemon> {
        let ids = ids
        return #Predicate { ids.contains($0.id) }
    }
}
