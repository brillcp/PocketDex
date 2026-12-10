import SwiftUI
import UIKit
import SwiftData
import Testing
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

/// Keeps the bag in memory.
@MainActor
final class FakeTrainer: TrainerStoring {
    var bag: BattleBag = .empty

    func battleBag() -> BattleBag { bag }
    func addToBag(_ itemName: String) {}
    func removeFromBag(_ itemName: String) {}
    func isFavorite(_ id: Int) -> Bool { false }
    @discardableResult
    func toggleFavorite(_ id: Int) -> Bool { false }
    func isCaught(_ id: Int) -> Bool { false }
}

extension BattleServices {
    /// Silent, spriteless services around `catalog`, with the standard rules
    /// and no waits between events.
    static func test(catalog: any BattleCatalogReading = StubCatalog()) -> BattleServices {
        BattleServices(
            audioPlayer: SilentAudio(),
            spriteLoader: NoSprites(),
            imageColorAnalyzer: NoColors(),
            catalog: catalog,
            rules: .standard,
            timing: .instant
        )
    }
}

/// Serves one chain for every id, or fails when there's none.
struct StubEvolutions: EvolutionServiceProtocol {
    let chain: EvolutionChain?

    func requestChain(id: String) async throws -> EvolutionChain {
        guard let chain else { throw URLError(.fileDoesNotExist) }
        return chain
    }
}

/// Offers `species` as the evolution whenever asked; `nil` for none.
struct FixedEvolution: EvolutionChecking {
    var species: Pokemon?

    func evolution(for pokemon: OwnedPokemon) async -> Pokemon? { species }
}

/// No form falls back to a base species' moves.
struct NoBaseForms: BaseFormLookup {
    func baseFormMoveNames(of pokemon: Pokemon) -> [String]? { nil }
}

/// One device's end of a connection. Messages sent here arrive at `peer`
/// (and are kept in `sent`); `deliver` hands this device an event.
@MainActor
final class FakeMessaging: PeerMessaging {
    private var continuations: [AsyncStream<MultipeerEvent>.Continuation] = []

    private(set) var sent: [BattleMessage<PokemonSummary>] = []
    var role: PeerBattle.Role?
    weak var peer: FakeMessaging?

    init(role: PeerBattle.Role?) {
        self.role = role
    }

    func events() -> AsyncStream<MultipeerEvent> {
        AsyncStream { continuations.append($0) }
    }

    func send(_ message: BattleMessage<PokemonSummary>) {
        sent.append(message)
        peer?.deliver(.message(message))
    }

    func disconnect() {}

    func deliver(_ event: MultipeerEvent) {
        for continuation in continuations {
            continuation.yield(event)
        }
    }

    /// A host and a guest, connected to each other.
    static func pair() -> (host: FakeMessaging, guest: FakeMessaging) {
        let host = FakeMessaging(role: .host)
        let guest = FakeMessaging(role: .guest)
        host.peer = guest
        guest.peer = host
        return (host, guest)
    }
}

extension Fixtures {
    static let statLookup = [
        "hp": 80, "attack": 80, "defense": 80,
        "special-attack": 80, "special-defense": 80, "speed": 80,
    ]

    /// A Pokémon in the app's own model: even base stats and a capture
    /// rate, saved in `context`.
    @MainActor
    static func pokemon(
        id: Int,
        name: String,
        types: [String] = ["normal"],
        moveNames: [String] = [],
        growthRateName: String? = nil,
        learnset: Learnset = Learnset([]),
        in context: ModelContext
    ) -> Pokemon {
        let pokemon = Pokemon(
            id: id,
            name: name,
            weight: 100,
            height: 10,
            cries: Cries(latest: nil),
            sprite: Sprite(front: "", back: nil),
            abilities: [],
            moveNames: moveNames,
            types: types.map { Type(type: APIItem(name: $0, url: "")) },
            stats: statLookup.map { Stat(baseStat: $0.value, stat: APIItem(name: $0.key, url: "")) },
            captureRate: 255,
            growthRateName: growthRateName,
            learnset: learnset
        )
        context.insert(pokemon)
        return pokemon
    }

    /// The same, as a battle against the AI gets it.
    @MainActor
    static func pokemonViewModel(id: Int, name: String, types: [String] = ["normal"], in context: ModelContext) -> PokemonViewModel {
        PokemonViewModel(pokemon: pokemon(id: id, name: name, types: types, in: context))
    }

    /// A Pokémon as it crosses the wire to the other device.
    static func summary(id: Int, name: String, stats: [String: Int] = statLookup) -> PokemonSummary {
        PokemonSummary(
            id: id, name: name, frontSprite: "", backSprite: nil,
            typeNames: ["normal"], statLookup: stats, cryURL: nil
        )
    }

    /// Hits hard and can't take a hit: a battle between two is over in a
    /// couple of rounds.
    static let glassCannon = [
        "hp": 1, "attack": 255, "defense": 5,
        "special-attack": 5, "special-defense": 5, "speed": 80,
    ]
}

/// Waits for `condition`, checking between turns of the main actor, for up
/// to `timeout`. For work that finishes on another task, like a message
/// arriving through a stream.
@MainActor
func waitUntil(timeout: Duration = .seconds(2), _ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now + timeout
    while !condition() {
        guard ContinuousClock.now < deadline else {
            Issue.record("Timed out waiting")
            return
        }
        try await Task.sleep(for: .milliseconds(5))
    }
}
