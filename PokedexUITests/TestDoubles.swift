import SwiftUI
import UIKit
import SwiftData
import PokeBattleKit
@testable import PokedexUI

/// Plays nothing.
struct SilentAudio: AudioPlaying {
    var isPlaying: Bool { false }
    func play(from url: String) async {}
    func stop() async {}
}

/// Has no sprites, so sprite colors stay unresolved.
struct NoSprites: SpriteLoading {
    func spriteImage(from urlString: String) async -> UIImage? { nil }
}

struct NoColors: ImageColorAnalyzing {
    func dominantColor(for id: Int, image: UIImage) async -> Color? { nil }
}

/// The AI opponent always uses its first move.
struct FirstMoveChooser: MoveChoosing {
    func chooseMove(
        attacker: Combatant,
        defender: Combatant,
        moves: [Move],
        defenderMoves: [Move],
        defenderSeenMoves: [String],
        typeChart: TypeChart,
        recentMoves: [String],
        turnNumber: Int,
        difficulty: Difficulty
    ) async -> Move? {
        moves.first
    }
}

/// Keeps the catches in memory.
@MainActor
final class FakeTrainer: TrainerStoring {
    private(set) var caught: [Int] = []

    func battleBag() -> BattleBag { .empty }
    func addToBag(_ itemName: String) {}
    func removeFromBag(_ itemName: String) {}
    func isOnTeam(_ id: Int) -> Bool { false }
    @discardableResult
    func toggleTeam(_ id: Int) -> Bool { false }
    func isCaught(_ id: Int) -> Bool { caught.contains(id) }
    func markCaught(_ id: Int) { caught.append(id) }
}

extension BattleServices {
    /// Silent, spriteless services around `catalog`, with the standard rules.
    static func test(catalog: any BattleCatalogReading = StubCatalog()) -> BattleServices {
        BattleServices(
            audioPlayer: SilentAudio(),
            spriteLoader: NoSprites(),
            imageColorAnalyzer: NoColors(),
            catalog: catalog,
            rules: .standard
        )
    }
}

extension Fixtures {
    /// A Pokémon in the app's own model, as a battle gets it: even base
    /// stats and a capture rate, saved in `context`.
    @MainActor
    static func pokemonViewModel(id: Int, name: String, types: [String] = ["normal"], in context: ModelContext) -> PokemonViewModel {
        let statNames = ["hp", "attack", "defense", "special-attack", "special-defense", "speed"]
        let pokemon = Pokemon(
            id: id,
            name: name,
            weight: 100,
            height: 10,
            cries: Cries(latest: nil),
            sprite: Sprite(front: "", back: nil),
            abilities: [],
            moveNames: [],
            types: types.map { Type(type: APIItem(name: $0, url: "")) },
            stats: statNames.map { Stat(baseStat: 80, stat: APIItem(name: $0, url: "")) },
            captureRate: 255
        )
        context.insert(pokemon)
        return PokemonViewModel(pokemon: pokemon)
    }
}
