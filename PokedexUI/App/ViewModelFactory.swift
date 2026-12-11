import SwiftUI
import SwiftData
import PokeBattleKit

/// Builds every screen's view model with exactly the services it needs.
///
/// The one place view models are wired to `AppContainer`, so views ask for
/// a view model (`viewModels.pokemonDetail(for:)`) instead of reaching into
/// the container for services. Reached through `Environment(\.viewModels)`.
///
/// Split by feature: `+Pokedex` (Pokédex, Items, Search, the shop),
/// `+Team` (My team, the starter), `+Battle` (wild battles and their
/// results) and `+Multiplayer` (Versus). This file holds the stores they
/// share.
struct ViewModelFactory: Sendable {
    let container: AppContainer
}

// MARK: - Building blocks
/// The stores and helpers the factory's files share, in one place. For the
/// factory only: views ask for view models, never for these.
extension ViewModelFactory {
    /// The UI reads through the container's main context; the app installs
    /// the same container in the scene, so it's the views' `modelContext`.
    @MainActor
    var modelContext: ModelContext { container.modelContainer.mainContext }

    /// The player's bag and money.
    @MainActor
    var bag: BagStore { BagStore(modelContext: modelContext) }

    /// The Pokédex's species, with their favorite and caught flags.
    @MainActor
    var species: SpeciesStore { SpeciesStore(modelContext: modelContext) }

    /// The player's own Pokémon.
    @MainActor
    var owned: OwnedPokemonStore { OwnedPokemonStore(modelContext: modelContext) }

    /// The imported items and their prices.
    @MainActor
    var itemStore: ItemStore { ItemStore(modelContext: modelContext) }

    /// Experience, prize money and dropped items after a battle, and the
    /// evolutions a level-up reaches.
    @MainActor
    var rewards: BattleRewards {
        BattleRewards(
            store: owned,
            wallet: bag,
            bag: bag,
            evolutions: LevelEvolutions(evolutionService: container.evolutionService, species: species)
        )
    }

    /// The player's Pokémon as team members, with the battle's rules and
    /// moves.
    @MainActor
    var teamMembers: TeamMembers {
        TeamMembers(species: species, catalog: container.battleCatalog, rules: container.battleRules)
    }

    @MainActor
    var movePools: MovePoolBuilder {
        MovePoolBuilder(catalog: container.battleCatalog, baseForms: SpeciesBaseForms(species: species))
    }
}
