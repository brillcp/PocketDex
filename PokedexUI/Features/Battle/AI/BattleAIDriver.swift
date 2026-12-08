import PokeBattleKit

/// The AI opponent's turn: whether to use an item from its bag
/// (PokeBattleKit's `ItemStrategy`) or which move (the AI's
/// `MoveChoosing`). Per battle, it tracks the opponent's recent picks (for
/// the recency penalty) and which player moves have been observed (so the
/// AI only reasons about scouted threats).
///
/// One driver per battle, owned by `BattleViewModel` on the main actor, so
/// this per-battle memory needs no locking. The shared `BattleAIService`
/// actor does the actual picking (it only remembers recent fighter
/// suggestions across battles).
@MainActor
final class BattleAIDriver {
    private let service: any MoveChoosing
    private let historyLimit: Int
    /// The difficulty this battle is played at, fixed when it starts.
    private let difficulty: Difficulty
    private var history: [String] = []
    private var turnNumber: Int = 0
    private(set) var playerSeenMoves: Set<String> = []

    init(service: any MoveChoosing, difficulty: Difficulty, historyLimit: Int = 4) {
        self.service = service
        self.difficulty = difficulty
        self.historyLimit = historyLimit
    }

    /// The AI's action this turn: an item if `ItemStrategy` picks one from
    /// its bag in `state` (judged on the player moves it has seen),
    /// otherwise its next move. `nil` if it has neither.
    func nextOpponentAction(
        in state: BattleState,
        opponentMoves: [Move],
        playerMoves: [Move],
        typeChart: TypeChart
    ) async -> BattleAction<Move>? {
        if let item = ItemStrategy.pick(
            for: .opponent,
            in: state,
            knownMoves: playerSeenMoves,
            typeChart: typeChart,
            difficulty: difficulty
        ) {
            let ai = state.opponent
            aiLog("Item (\(difficulty)): \(ai.name) \(ai.currentHP)/\(ai.maxHP) HP, \(ai.status.displayName) -> \(item.name)")
            return .item(item)
        }
        let move = await nextOpponentMove(
            attacker: state.opponent,
            defender: state.player,
            opponentMoves: opponentMoves,
            playerMoves: playerMoves,
            typeChart: typeChart
        )
        return move.map { .move($0) }
    }

    /// Ask the service for the AI's next move. Updates the rolling
    /// recent-moves window on its way out. `nil` if the AI has no move to
    /// use (see `MoveChoosing.chooseMove`).
    func nextOpponentMove(
        attacker: Combatant,
        defender: Combatant,
        opponentMoves: [Move],
        playerMoves: [Move],
        typeChart: TypeChart
    ) async -> Move? {
        turnNumber += 1
        guard let pick = await service.chooseMove(
            attacker:          attacker,
            defender:          defender,
            moves:             opponentMoves,
            defenderMoves:     playerMoves,
            defenderSeenMoves: Array(playerSeenMoves),
            typeChart:         typeChart,
            recentMoves:       history,
            turnNumber:        turnNumber,
            difficulty:        difficulty
        ) else { return nil }
        history.append(pick.name)
        if history.count > historyLimit { history.removeFirst() }
        return pick
    }

    /// Forget this battle's history and scouted moves, for a rematch.
    func reset() {
        history = []
        turnNumber = 0
        playerSeenMoves = []
    }

    /// Add `name` to the seen set if `events` show the player actually
    /// used a move this turn (i.e. wasn't fully paralyzed or asleep).
    func recordPlayerUsed(_ name: String, in events: [Event]) {
        let acted = events.contains { event in
            if case .used(.player, _) = event { return true }
            return false
        }
        if acted { playerSeenMoves.insert(name) }
    }
}
