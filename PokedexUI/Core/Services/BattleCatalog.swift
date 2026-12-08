import Synchronization
import PokeBattleKit

/// Reading the battle move and type catalogue. Most code only needs this;
/// the catalogue downloads once (then reads from its disk cache), so
/// `typeChart` is `nil` and `allMoves` empty until it has loaded.
protocol BattleCatalogReading: Sendable {
    /// The type chart, or `nil` while the catalogue is still loading.
    var typeChart: TypeChart? { get }
    /// Every move in the catalogue (empty while loading).
    var allMoves: [Move] { get }
    /// The move with this API name (e.g. "thunderbolt"), if it's loaded.
    func move(named name: String) -> Move?
}

/// Loading the catalogue: only app launch and the loadout screen (which
/// retries a failed launch load) need this.
protocol BattleCatalogLoading: Sendable {
    /// Loads the catalogue, or retries after a failed load. Safe to call
    /// repeatedly and concurrently: later calls share or skip the load.
    func load() async throws
}

/// The battle catalogue, behind protocols so app code reaches it through
/// `AppContainer`.
typealias BattleCatalog = BattleCatalogReading & BattleCatalogLoading

/// The live catalogue: every PokeAPI move and type, fetched with the app's
/// own client and turned into PokeBattleKit's `Move`s and `TypeChart`.
/// Read from disk after the first launch.
///
/// Written once by `load()` (usually from a background task) and read from
/// any thread afterwards (views, AI work, the battle engine), so it lives
/// behind a `Mutex`.
final class PokeAPIBattleCatalog: BattleCatalog {
    private let api: any PokeAPIFetching
    private let cache: BattleCatalogCache
    private let state = Mutex(State())

    /// What `load()` has published, plus the in-flight load so concurrent
    /// callers share one download instead of each starting one.
    private struct State: Sendable {
        var moves: [String: Move] = [:]
        var typeChart: TypeChart?
        var isLoaded = false
        var loading: Task<Void, any Error>?
    }

    var typeChart: TypeChart? { state.withLock(\.typeChart) }
    var allMoves: [Move] { state.withLock { Array($0.moves.values) } }

    init(api: any PokeAPIFetching = PokeAPIClient(), cache: BattleCatalogCache = BattleCatalogCache()) {
        self.api = api
        self.cache = cache
    }
}

// MARK: - Public functions

extension PokeAPIBattleCatalog {
    func move(named name: String) -> Move? {
        state.withLock { $0.moves[name] }
    }

    /// After a successful load it's a no-op; while a load is in flight later
    /// callers await that same load. A failed load throws to every waiting
    /// caller, and the next call starts a fresh attempt.
    func load() async throws {
        let load: Task<Void, any Error>? = state.withLock { state in
            if state.isLoaded { return nil }
            if let inFlight = state.loading { return inFlight }
            let task = Task { try await loadAll() }
            state.loading = task
            return task
        }
        guard let load else { return }

        do {
            try await load.value
        } catch {
            // Only clear our own failed load: by the time this waiter
            // resumes, an earlier waiter may already have cleared it and a
            // new caller started a fresh attempt that mustn't be dropped.
            state.withLock { state in
                if state.loading == load { state.loading = nil }
            }
            throw error
        }
    }
}

// MARK: - Private functions

private extension PokeAPIBattleCatalog {
    /// Loads both halves, then publishes them in one locked write so readers
    /// never see a type chart without its moves (or the reverse).
    func loadAll() async throws {
        async let typeChart = loadTypeChart()
        async let moves = loadMoves()
        let loadedMoves = try await moves
        let chart = try await typeChart
        let movesByName = Dictionary(loadedMoves.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })

        state.withLock { state in
            state.typeChart = chart
            state.moves = movesByName
            state.isLoaded = true
            state.loading = nil
        }
    }

    func loadTypeChart() async throws -> TypeChart {
        if let cached = cache.typeChart() { return cached }
        let types = try await api.fetchAll(PokeAPIType.self, list: .typeList(limit: 100), detail: { .typeDetails($0) })
        let chart = TypeChart(pokeAPI: types)
        cache.save(chart)
        return chart
    }

    func loadMoves() async throws -> [Move] {
        if let cached = cache.moves() { return cached }
        let moves = try await api.fetchAll(PokeAPIMove.self, list: .moveList(limit: 2000), detail: { .moveDetails($0) })
            .map(Move.init(pokeAPI:))
        cache.save(moves)
        return moves
    }
}
