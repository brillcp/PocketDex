import Foundation
import Testing
import PokeBattleKit
@testable import PokedexUI

@Suite("Battle catalogue")
struct BattleCatalogTests {
    @Test("Is empty until it has loaded")
    func emptyBeforeLoading() {
        let catalog = PokeAPIBattleCatalog(api: FakePokeAPI(), cache: Self.emptyCache())
        #expect(catalog.typeChart == nil)
        #expect(catalog.allMoves.isEmpty)
        #expect(catalog.move(named: "tackle") == nil)
    }

    @Test("Builds the moves and the type chart, leaving out non-battle types")
    func loads() async throws {
        let catalog = PokeAPIBattleCatalog(api: FakePokeAPI(), cache: Self.emptyCache())
        try await catalog.load()

        #expect(catalog.allMoves.map(\.name) == ["tackle"])
        #expect(catalog.move(named: "tackle")?.power == 40)
        let chart = try #require(catalog.typeChart)
        #expect(chart.multiplier(attacking: "fire", defenders: ["grass"]) == 2)
        #expect(chart.attackers["shadow"] == nil)
    }

    @Test("Concurrent loads share one download")
    func sharesALoad() async throws {
        let api = FakePokeAPI()
        let catalog = PokeAPIBattleCatalog(api: api, cache: Self.emptyCache())
        async let first: Void = catalog.load()
        async let second: Void = catalog.load()
        _ = try await (first, second)
        try await catalog.load()

        #expect(await api.listRequests == 2, "One moves list and one types list")
    }

    @Test("Reads the cache instead of downloading again")
    func readsTheCache() async throws {
        let cache = Self.emptyCache()
        try await PokeAPIBattleCatalog(api: FakePokeAPI(), cache: cache).load()

        let offline = FakePokeAPI(failures: .max)
        let catalog = PokeAPIBattleCatalog(api: offline, cache: cache)
        try await catalog.load()

        #expect(catalog.move(named: "tackle") != nil)
        #expect(catalog.typeChart != nil)
        #expect(await offline.listRequests == 0)
    }

    @Test("Tries again after a failed load")
    func retries() async throws {
        let catalog = PokeAPIBattleCatalog(api: FakePokeAPI(failures: 1), cache: Self.emptyCache())
        await #expect(throws: FakePokeAPI.Failure.self) { try await catalog.load() }
        #expect(catalog.typeChart == nil)

        try await catalog.load()
        #expect(catalog.typeChart != nil)
    }
}

// MARK: - Private functions

private extension BattleCatalogTests {
    /// A cache in a fresh folder of its own.
    static func emptyCache() -> BattleCatalogCache {
        BattleCatalogCache(directory: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
    }
}

/// PokeAPI with one move and two types (one of them not a battle type).
/// Its first `failures` list requests throw.
private actor FakePokeAPI: PokeAPIFetching {
    struct Failure: Error {}

    private var failuresLeft: Int
    private(set) var listRequests = 0

    init(failures: Int = 0) {
        failuresLeft = failures
    }

    func fetch<T: Decodable & Sendable>(_ request: PokeAPIRequest, as type: T.Type) async throws -> T {
        throw Failure()
    }

    func fetchData(_ request: PokeAPIRequest) async throws -> Data {
        throw Failure()
    }

    func fetchAll<T: Decodable & Sendable>(
        _ type: T.Type,
        list: PokeAPIRequest,
        detail: @escaping @Sendable (String) -> PokeAPIRequest,
        onTick: (@Sendable () async -> Void)?
    ) async throws -> [T] {
        listRequests += 1
        if failuresLeft > 0 {
            failuresLeft -= 1
            throw Failure()
        }
        let json = switch list {
        case .moveList: Self.moves
        default: Self.types
        }
        return try JSONDecoder.pokeAPI().decode([T].self, from: Data(json.utf8))
    }

    static let moves = """
    [{"name":"tackle","power":40,"accuracy":100,"pp":35,"priority":0,"damage_class":{"name":"physical"},
      "type":{"name":"normal"},"meta":null,"stat_changes":[],"effect_chance":null,"target":{"name":"selected-pokemon"}}]
    """

    static let types = """
    [{"name":"fire","damage_relations":{"double_damage_to":[{"name":"grass"}],"half_damage_to":[{"name":"water"}],
      "no_damage_to":[],"double_damage_from":[],"half_damage_from":[],"no_damage_from":[]}},
     {"name":"shadow","damage_relations":{"double_damage_to":[],"half_damage_to":[],"no_damage_to":[],
      "double_damage_from":[],"half_damage_from":[],"no_damage_from":[]}}]
    """
}
