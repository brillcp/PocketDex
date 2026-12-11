import SwiftUI
import PokeBattleKit

/// Drives `PokemonDetailView`: one species' page.
///
/// Created by the presenting view and owned by `PokemonDetailView` as
/// `@State`. It's given only the services it uses; sprite download and
/// color analysis run inside those services, and only the finished `Image`
/// and `Color` are assigned here on the main actor.
@MainActor
@Observable
final class PokemonDetailViewModel {
    private let evolutionService: EvolutionServiceProtocol
    private let spriteLoader: SpriteLoading
    private let imageColorAnalyzer: ImageColorAnalyzing
    private let audioPlayer: AudioPlaying
    private let battleCatalog: any BattleCatalogReading
    private let species: any SpeciesLookup
    private let favorites: any FavoritesStoring

    /// Display-ready data for the focused pokemon.
    var pokemon: PokemonViewModel
    /// Whether this species is a favorite, mirrored from SwiftData.
    var isFavorite: Bool
    /// Front sprite image once loaded, otherwise `nil`.
    var sprite: Image?
    /// Dominant color extracted from the sprite, used as accent.
    var color: Color?
    /// Resolved evolution chain stages; empty until `loadEvolutionChain` runs.
    var evolutionStages: [EvolutionChain.Stage] = []

    init(
        summary: Pokemon,
        species: any SpeciesLookup,
        evolutionService: EvolutionServiceProtocol,
        spriteLoader: SpriteLoading,
        imageColorAnalyzer: ImageColorAnalyzing,
        audioPlayer: AudioPlaying,
        battleCatalog: any BattleCatalogReading,
        favorites: any FavoritesStoring
    ) {
        self.isFavorite = summary.isFavorite
        self.pokemon = PokemonViewModel(pokemon: summary)
        self.evolutionService = evolutionService
        self.spriteLoader = spriteLoader
        self.imageColorAnalyzer = imageColorAnalyzer
        self.audioPlayer = audioPlayer
        self.battleCatalog = battleCatalog
        self.species = species
        self.favorites = favorites
    }
}

// MARK: - Public functions

extension PokemonDetailViewModel {
    /// For the type chart section; `nil` while the battle catalogue loads.
    var typeChart: TypeChart? { battleCatalog.typeChart }

    /// Fetch evolution chain from cache or network.
    func loadEvolutionChain() async {
        guard evolutionStages.isEmpty,
              let chainId = pokemon.evolutionChainId
        else { return }
        guard let chain = try? await evolutionService.requestChain(id: "\(chainId)") else { return }
        evolutionStages = chain.stages
    }

    /// Load front sprite image and extract dominant color for `colorScheme`.
    /// Rerun on a scheme change: the sprite and scan are both cached.
    func loadSpritesAndColor(colorScheme: ColorScheme) async {
        guard let image = await spriteLoader.spriteImage(from: pokemon.frontSprite) else { return }
        sprite = Image(uiImage: image)
        if let color = await imageColorAnalyzer.dominantColor(for: pokemon.id, image: image, colorScheme: colorScheme) {
            self.color = color
        }
    }

    /// Saves through the favorites store, then mirrors the new value into
    /// the display snapshot.
    func toggleFavorite() {
        let favorite = favorites.toggleFavorite(pokemon.id)
        pokemon.isFavorite = favorite
        isFavorite = favorite
    }

    /// Play the pokemon's cry audio.
    func playCry() async {
        guard let cryURL = pokemon.latestCry else { return }
        await audioPlayer.play(from: cryURL)
    }

    /// Fetch a Pokemon by species id for evolution navigation.
    func pokemonForEvolution(speciesId: Int) -> Pokemon? {
        species.species(id: speciesId)
    }
}
