import Foundation
import SwiftData
import PokeBattleKit

/// One Pokémon the player owns: their starter or a catch, with its own
/// level, experience and moves.
///
/// Separate from the Pokédex's `Pokemon` rows, which are species data, and
/// keyed to its species by `speciesID` rather than related to it, like
/// `BagItem`, so it survives the Pokédex being imported again.
@Model
final class OwnedPokemon {
    @Attribute(.unique) var id: UUID
    /// The Pokédex `Pokemon.id` of its species; changes when it evolves.
    var speciesID: Int
    var level: Int
    /// Total experience on its growth rate.
    var experience: Int
    /// Its growth rate's PokeAPI name. An evolution line shares one, so it
    /// stays the same through evolutions.
    var growthRateName: String
    /// Every move it has learned, in the order learned. Moves are never
    /// forgotten.
    var learnedMoves: [String]
    /// The up to four moves it takes into battle, in order; all learned.
    var carriedMoves: [String]
    var caughtAt: Date

    /// A Pokémon at the start of `level` that has learned `learnedMoves` and
    /// carries the last four of them.
    init(speciesID: Int, level: Int, growthRate: GrowthRate, learnedMoves: [String], caughtAt: Date = .now) {
        let progress = LevelProgress(level: level, rate: growthRate)
        self.id = UUID()
        self.speciesID = speciesID
        self.level = progress.level
        self.experience = progress.experience
        self.growthRateName = growthRate.rawValue
        self.learnedMoves = learnedMoves
        self.carriedMoves = Array(learnedMoves.suffix(Self.maxCarriedMoves))
        self.caughtAt = caughtAt
    }
}

extension OwnedPokemon {
    /// What one award of experience changed.
    struct Growth: Equatable {
        let levelUp: LevelProgress.LevelUp
        /// Moves learned on the way, in the order learned.
        let newMoves: [String]
    }

    /// How many moves a Pokémon takes into battle.
    static let maxCarriedMoves = 4

    /// A new Pokémon of `species` at `level`. It knows every move its
    /// species learns by then and carries the last four, like a wild
    /// Pokémon in the games. A species without a growth rate (forms
    /// PokeAPI has no species data for) levels at the medium rate.
    convenience init(species: Pokemon, level: Int, caughtAt: Date = .now) {
        self.init(
            speciesID: species.id,
            level: level,
            growthRate: species.growthRate ?? .medium,
            learnedMoves: species.learnset.moves(upTo: level),
            caughtAt: caughtAt
        )
    }

    var growthRate: GrowthRate {
        GrowthRate(rawValue: growthRateName) ?? .medium
    }

    /// Its level and experience on its growth rate.
    var progress: LevelProgress {
        var progress = LevelProgress(level: level, rate: growthRate)
        progress.gain(experience - progress.experience)
        return progress
    }

    /// Adds `points` of experience. A level-up teaches it the moves
    /// `learnset` (its species') lists on the way. Returns what changed, or
    /// `nil` when the level stays.
    @discardableResult
    func gain(_ points: Int, learnset: Learnset) -> Growth? {
        var progress = self.progress
        let levelUp = progress.gain(points)
        experience = progress.experience
        guard let levelUp else { return nil }
        level = levelUp.to
        let newMoves = learn(learnset.moves(learnedAfter: levelUp.from, upTo: levelUp.to))
        return Growth(levelUp: levelUp, newMoves: newMoves)
    }

    /// Becomes `species`, keeping its level, experience and moves, and
    /// learns the moves the new species knows by its level. Returns those
    /// moves.
    @discardableResult
    func evolve(into species: Pokemon) -> [String] {
        speciesID = species.id
        return learn(species.learnset.moves(upTo: level))
    }

    /// Takes `moves` into battle: the first four that it has learned, in
    /// order, without repeats. Keeps the current ones if none are learned.
    func carry(_ moves: [String]) {
        var picked: [String] = []
        for move in moves where learnedMoves.contains(move) && !picked.contains(move) {
            picked.append(move)
        }
        guard !picked.isEmpty else { return }
        carriedMoves = Array(picked.prefix(Self.maxCarriedMoves))
    }
}

// MARK: - Private functions

private extension OwnedPokemon {
    /// Adds the moves it hasn't learned yet, and carries them while it
    /// carries fewer than four. Returns the ones that were new.
    func learn(_ moves: [String]) -> [String] {
        let new = moves.filter { !learnedMoves.contains($0) }
        learnedMoves.append(contentsOf: new)
        for move in new where carriedMoves.count < Self.maxCarriedMoves {
            carriedMoves.append(move)
        }
        return new
    }
}
