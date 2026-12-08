import Foundation
import PokeBattleKit

/// The battle catalogue as JSON files in the Caches directory.
///
/// The files never expire; the OS may purge them under storage pressure, in
/// which case the next launch downloads again. Reads are best-effort: a
/// missing or undecodable file (for example after a `Move` format change)
/// returns `nil`, so the catalogue refetches and overwrites it. Writes are
/// atomic, so a crash mid-save can't leave a truncated file.
struct BattleCatalogCache: Sendable {
    private let directory: URL

    /// `Caches/PokeBattleKit/`, where PokeBattleKit kept these files when it
    /// did its own downloading, so existing caches are still read.
    init(directory: URL = URL.cachesDirectory.appending(path: "PokeBattleKit", directoryHint: .isDirectory)) {
        self.directory = directory
    }
}

// MARK: - Public functions

extension BattleCatalogCache {
    func moves() -> [Move]? { load([Move].self, from: Self.movesFile) }
    func typeChart() -> TypeChart? { load(TypeChart.self, from: Self.typeChartFile) }

    func save(_ moves: [Move]) { save(moves, to: Self.movesFile) }
    func save(_ typeChart: TypeChart) { save(typeChart, to: Self.typeChartFile) }
}

// MARK: - Private functions

private extension BattleCatalogCache {
    /// Versioned so caches written before a `Move` format change are
    /// ignored and refetched rather than failing to decode forever.
    static let movesFile = "moves_v3.json"
    static let typeChartFile = "type_chart.json"

    func load<T: Decodable>(_ type: T.Type, from filename: String) -> T? {
        guard let data = try? Data(contentsOf: directory.appending(path: filename)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    /// Best-effort: a failed write only means downloading again next launch.
    func save<T: Encodable>(_ value: T, to filename: String) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: directory.appending(path: filename), options: .atomic)
    }
}
