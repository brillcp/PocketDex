import Foundation
import SwiftData
import PokeBattleKit

/// One Pokémon the player owns: their starter or a catch, with its own
/// level, experience and moves.
///
/// Separate from the Pokédex's `Pokemon` rows, which are species data, and
/// keyed to its species by `speciesID` rather than related to it, like
/// `BagItem`, so it survives the Pokédex being imported again. The rules
/// are PokeBattleKit's: raising it (levels, learning, carrying, evolving)
/// is `TrainedPokemon`, and how it is between battles (HP lost, status,
/// PP used) is `PokemonCondition`. This model only stores their fields.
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
    /// The battle HP it has lost; 0 at full (`PokemonCondition.hpLost`).
    var hpLost: Int = 0
    /// Its status, PokeBattleKit's `Status` raw value; "none" when it has
    /// none.
    var statusName: String = Status.none.rawValue
    /// Turns left to sleep, while asleep.
    var sleepTurns: Int = 0
    /// The moves that have used PP, paired by index with
    /// `ppUsedAmounts` (`PokemonCondition.ppUsed`).
    var ppUsedMoves: [String] = []
    /// The PP each of `ppUsedMoves` has used.
    var ppUsedAmounts: [Int] = []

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
    typealias Growth = TrainedPokemon.Growth

    /// How many moves a Pokémon takes into battle.
    static let maxCarriedMoves = TrainedPokemon.maxCarriedMoves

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
    var progress: LevelProgress { trained.progress }

    /// Adds `points` of experience. A level-up teaches it the moves
    /// `learnset` (its species') lists on the way. Returns what changed, or
    /// `nil` when the level stays.
    @discardableResult
    func gain(_ points: Int, learnset: Learnset) -> Growth? {
        var trained = self.trained
        let growth = trained.gain(points, learnset: learnset)
        self.trained = trained
        return growth
    }

    /// Becomes `species`, keeping its level, experience and moves, and
    /// learns the moves the new species knows by its level. Returns those
    /// moves.
    @discardableResult
    func evolve(into species: Pokemon) -> [String] {
        var trained = self.trained
        let learned = trained.evolve(learnset: species.learnset)
        self.trained = trained
        speciesID = species.id
        return learned
    }

    /// How it is between battles: HP lost, status, sleep turns left and
    /// PP used.
    var condition: PokemonCondition {
        get {
            PokemonCondition(
                hpLost: hpLost,
                status: Status(rawValue: statusName) ?? .none,
                sleepTurns: sleepTurns,
                ppUsed: Dictionary(zip(ppUsedMoves, ppUsedAmounts), uniquingKeysWith: { first, _ in first })
            )
        }
        set {
            hpLost = newValue.hpLost
            statusName = newValue.status.rawValue
            sleepTurns = newValue.sleepTurns
            let used = newValue.ppUsed.sorted { $0.key < $1.key }
            ppUsedMoves = used.map(\.key)
            ppUsedAmounts = used.map(\.value)
        }
    }

    /// Its status between battles.
    var status: Status { condition.status }

    /// Whether it has lost HP, has a status or has used PP.
    var needsHealing: Bool { condition.needsHealing }

    /// `combatant`, this Pokémon as a battle builds it at full HP, with its
    /// condition.
    func withCondition(_ combatant: Combatant) -> Combatant {
        condition.applied(to: combatant)
    }

    /// Keeps `combatant`'s condition, as it left a battle or after an item.
    /// PP used by a move it didn't take along is kept too.
    func keepCondition(of combatant: Combatant) {
        condition = PokemonCondition(of: combatant, after: condition)
    }

    /// Back to full HP and PP with no status, as at the Healing Center.
    func heal() {
        condition = .healthy
    }

    /// Everything it stores, as values: compares unequal as soon as any of
    /// it changes, so a list of the player's Pokémon knows to rebuild.
    struct Snapshot: Equatable {
        let id: UUID
        let speciesID: Int
        let trained: TrainedPokemon
        let condition: PokemonCondition
    }

    var snapshot: Snapshot {
        Snapshot(id: id, speciesID: speciesID, trained: trained, condition: condition)
    }

    /// Takes `moves` into battle: the first four that it has learned, in
    /// order, without repeats. Keeps the current ones if none are learned.
    func carry(_ moves: [String]) {
        var trained = self.trained
        trained.carry(moves)
        self.trained = trained
    }
}

// MARK: - Private functions

private extension OwnedPokemon {
    /// Its saved fields as PokeBattleKit's `TrainedPokemon`, which holds
    /// the rules of raising it; setting it saves the result back.
    var trained: TrainedPokemon {
        get {
            TrainedPokemon(rate: growthRate, experience: experience, learnedMoves: learnedMoves, carriedMoves: carriedMoves)
        }
        set {
            level = newValue.level
            experience = newValue.experience
            learnedMoves = newValue.learnedMoves
            carriedMoves = newValue.carriedMoves
        }
    }
}
