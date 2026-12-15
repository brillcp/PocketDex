import SwiftUI
import SwiftData
import PokeBattleKit

/// Process-wide composition root for dependency injection. Constructed once at
/// app launch and exposed via `Environment(\.container)`. The `static let live`
/// instance wires real implementations; tests and previews can call `init(...)`
/// directly and pass mocks per parameter without restating the others.
///
/// Owns the shared `ModelContainer`: the UI reads through its main context
/// while the background `PokedexStore` writes through its own context on the
/// same container, so the screens show what an import saves.
///
/// `Sendable`, so it can be the environment's default: every member is an
/// immutable reference to a Sendable service.
final class AppContainer: Sendable {
    let modelContainer: ModelContainer

    let repository:         PokedexRepositoryProtocol
    let evolutionService:   EvolutionServiceProtocol
    let spriteLoader:       SpriteLoading
    let imageColorAnalyzer: ImageColorAnalyzing
    let audioPlayer:        AudioPlaying
    let battleAI:           BattleAIServiceProtocol
    /// The battle move and type catalogue.
    let battleCatalog:      BattleCatalog
    let multipeerService:   any MultipeerServicing
    /// Level and battle length for every fight (see PokeBattleKit's
    /// `BattleRules`). Both sides of a battle, and both peers in
    /// multiplayer, build their combatants with these.
    let battleRules:        BattleRules

    init(
        modelContainer:     ModelContainer           = AppContainer.makeModelContainer(),
        repository:         PokedexRepositoryProtocol? = nil,
        evolutionService:   (any EvolutionServiceProtocol & EvolutionPrefetching)? = nil,
        spriteLoader:       SpriteLoading            = SpriteLoader(),
        imageColorAnalyzer: ImageColorAnalyzing      = ImageColorAnalyzer(),
        audioPlayer:        AudioPlaying             = AudioPlayer(),
        battleCatalog:      BattleCatalog            = PokeAPIBattleCatalog(),
        battleAI:           BattleAIServiceProtocol? = nil,
        multipeerService:   any MultipeerServicing   = MultipeerService(),
        battleRules:        BattleRules              = .standard
    ) {
        // The repository and evolution service default to one background
        // store on `modelContainer`, and the repository reuses the evolution
        // service so chains prefetched on first launch are persisted where
        // detail screens later look them up.
        let stores = PokedexStoreProvider(modelContainer: modelContainer)
        let evolutionService = evolutionService ?? EvolutionService(stores: stores)
        self.modelContainer     = modelContainer
        self.repository         = repository ?? PokedexRepository(
            stores: stores,
            evolutionService: evolutionService
        )
        self.evolutionService   = evolutionService
        self.spriteLoader       = spriteLoader
        self.imageColorAnalyzer = imageColorAnalyzer
        self.audioPlayer        = audioPlayer
        self.battleCatalog      = battleCatalog
        self.battleAI           = battleAI ?? BattleAIService(catalog: battleCatalog)
        self.multipeerService   = multipeerService
        self.battleRules        = battleRules
    }

    /// Production composition. Reached via `Environment(\.container)`; also
    /// used by Previews to keep the tree close to the live wiring. The app
    /// scene and the environment default share this one instance, and so one
    /// SwiftData store.
    static let live = AppContainer()
}

extension AppContainer {
    /// Schema for every persisted root model; related models (`Ability`,
    /// `ItemDetail`, …) are discovered through their relationships. Pass
    /// `inMemory: true` for previews and tests. A failure here means the
    /// on-disk store can't be opened, which the app can't recover from.
    static func makeModelContainer(inMemory: Bool = false) -> ModelContainer {
        do {
            return try ModelContainer(
                for: Pokemon.self, ItemData.self, EvolutionChainEntity.self, BagItem.self, Wallet.self, OwnedPokemon.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory)
            )
        } catch {
            fatalError("Failed to create the SwiftData container: \(error)")
        }
    }
}
