import PokeBattleKit

/// The AI opponent's decisions: the move a wild Pokémon uses each turn,
/// at the `difficulty` it plays at.
typealias BattleAIServiceProtocol = MoveChoosing

protocol MoveChoosing: Sendable {
    /// Pick the move for this turn. `defenderSeenMoves` is the subset of
    /// the defender's moves already used in the current battle; the AI only
    /// reasons about those, like a human opponent would. `nil` only when
    /// `moves` is empty and Struggle isn't loaded.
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
    ) async -> Move?
}

/// The AI opponent, built on PokeBattleKit's rule-based AI: each move is
/// `MoveStrategy`'s pick for the difficulty, then its corrections.
///
/// There's no language model: every decision is deterministic per
/// difficulty (or seeded random), instant, works on every device, and is
/// exactly what PokeBattleKit's whole-Pokédex simulation tests. An actor so
/// the scoring stays off the main actor.
actor BattleAIService {
    /// For Struggle, the fallback when an attacker has no moves.
    private let catalog: any BattleCatalogReading

    init(catalog: any BattleCatalogReading) {
        self.catalog = catalog
    }
}

extension BattleAIService: MoveChoosing {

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
        guard let first = moves.first ?? catalog.move(named: "struggle") else { return nil }
        // Information parity: the AI only knows the player's moves it has
        // seen used, as a human opponent would.
        let scouted = defender.knowing(onlyMoves: defenderSeenMoves)
        let pick = MoveStrategy.heuristicPick(
            attacker: attacker, defender: scouted, moves: moves, typeChart: typeChart,
            recentMoves: recentMoves, difficulty: difficulty
        ) ?? first
        let fallback = MoveStrategy.strongestAttack(attacker: attacker, defender: scouted, moves: moves, typeChart: typeChart) ?? pick
        let final = MoveStrategy.adjust(
            pick: pick, attacker: attacker, defender: scouted,
            moves: moves, typeChart: typeChart, fallback: fallback
        )
        AIDebugLog.log(.move(
            turn: turnNumber, difficulty: difficulty, attacker: attacker, defender: defender,
            pick: final.name, adjustedFrom: final.name != pick.name ? pick.name : nil
        ))
        return final
    }
}
