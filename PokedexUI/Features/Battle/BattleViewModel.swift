import SwiftUI
import PokeBattleKit

/// Drives `BattleView`: whether the player can act, and what happens when
/// they do. Everything shown (state, log, moves, animations) lives in its
/// `BattleStage`.
///
/// Two conformers: `BattleViewModel` (local `BattleEngine` vs. the AI) and
/// `MultiplayerBattleViewModel` (rounds resolved by the host device). Both
/// play their rounds through a `BattleStage`, so the screen behaves the
/// same either way.
@MainActor
protocol BattleViewModelProtocol: AnyObject {
    /// Everything the battle screen shows.
    var stage: BattleStage { get }
    /// Whether the player can choose an action now: the battle is ready
    /// with no error, no turn is playing, there's no winner yet, and (in
    /// multiplayer) no action is already committed.
    var canAct: Bool { get }

    /// Entrance animation, sprite colors, and any setup; run from `.task`.
    func prepare() async
    /// The player's action for this turn: a move, or an item from the bag.
    func perform(_ action: BattleAction<Move>) async
}

extension BattleViewModelProtocol {
    /// Whether the bag can be opened to use an item: the player can act and
    /// the state allows items this turn (`BattleState.mayUseItems`). Which
    /// item is the state's call too (`BattleState.canUse(_:by:)`).
    var canUseItem: Bool {
        canAct && stage.state?.mayUseItems(.player) == true
    }
}

/// A battle that can be replayed from the start once it's over. Only
/// battles against the AI: a rematch between two devices would need both
/// players to agree.
@MainActor
protocol BattleRematching: AnyObject {
    var canRestart: Bool { get }
    /// Reset to the opening state and replay the entrance.
    func restart() async
}

/// `BattleViewModelProtocol` and `BattleRematching` for single-player
/// battles against an AI opponent.
///
/// Each turn: ask `BattleAIDriver` for the opponent's action (an item from
/// its bag or a move), resolve the round synchronously with the value-type
/// `BattleEngine`, then play the events on the stage.
///
/// The player brings "My bag"; the opponent only has a bag on hard
/// (`ItemStrategy.bag(for:)`). Both are the battle's own copies in
/// `BattleState`, so the saved bag isn't used up, and each side may use up
/// to `BattleRules.itemsPerBattle` items.
@MainActor
@Observable
final class BattleViewModel {
    private let opponentMoves: [Move]
    private let playerMoves: [Move]
    private let aiDriver: BattleAIDriver
    /// Where a catch of the opponent is recorded.
    private let trainer: any TrainerStoring
    private let opponentID: Int
    /// The authoritative battle; the stage shows a copy that follows its
    /// events.
    private var engine: BattleEngine?
    /// The opening state, kept so a rematch can start over from it.
    private let initialState: BattleState
    /// The opponent was caught, so there's no one left to rematch.
    private var opponentCaught = false

    let stage: BattleStage

    init(
        player: PokemonViewModel,
        opponent: PokemonViewModel,
        playerMoves: [Move],
        opponentMoves: [Move],
        playerBag: BattleBag,
        wild: WildEncounter?,
        difficulty: Difficulty,
        aiService: any MoveChoosing,
        services: BattleServices,
        trainer: any TrainerStoring
    ) {
        // Same rules for both sides and no HP edge for the player. The
        // difficulty sets the opponent's level, the classic way: below the
        // player's on easy, equal on fair, above on hard.
        let p = Combatant(
            pokemon: player,
            moves: playerMoves.map { MoveSnapshot(from: $0) },
            rules: services.rules
        )
        let o = Combatant(
            pokemon: opponent,
            moves: opponentMoves.map { MoveSnapshot(from: $0) },
            rules: services.rules,
            level: services.rules.opponentLevel(for: difficulty)
        )
        let initialState = BattleState(
            player: p,
            opponent: o,
            playerBag: playerBag,
            opponentBag: ItemStrategy.bag(for: difficulty),
            rules: services.rules,
            wild: wild
        )
        let stage = BattleStage(
            player: .init(id: player.id, name: player.name, frontSprite: player.frontSprite, cry: player.latestCry),
            opponent: .init(id: opponent.id, name: opponent.name, frontSprite: opponent.frontSprite, cry: opponent.latestCry),
            moves: playerMoves,
            state: initialState,
            entrance: .wild,
            services: services
        )
        self.playerMoves   = playerMoves
        self.opponentMoves = opponentMoves
        self.aiDriver      = BattleAIDriver(service: aiService, difficulty: difficulty)
        self.trainer       = trainer
        self.opponentID    = opponent.id
        self.initialState  = initialState
        self.stage         = stage
        aiLog("Bags: player \(initialState.playerBag.counts), opponent \(initialState.opponentBag.counts), limit \(initialState.itemUseLimit.map { "\($0)" } ?? "none")")
        // Read without trapping: if the battle catalogue hasn't loaded, the
        // battle can't start and says so instead of crashing.
        if let chart = services.catalog.typeChart {
            activateEngine(state: initialState, chart: chart)
        } else {
            stage.errorMessage = Localized("battle.error.dataNotLoaded")
        }
    }
}

// MARK: - Public functions
extension BattleViewModel: BattleViewModelProtocol {
    var canAct: Bool {
        engine != nil && stage.errorMessage == nil && !stage.isResolvingTurn && stage.winner == nil
    }

    func prepare() async {
        await stage.prepare()
    }

    func perform(_ action: BattleAction<Move>) async {
        if case .item = action, !canUseItem { return }
        await play(action)
    }
}

extension BattleViewModel: BattleRematching {
    /// Not after a catch: the opponent is in a Poké Ball now.
    var canRestart: Bool {
        stage.winner != nil && !stage.isResolvingTurn && engine != nil && !opponentCaught
    }

    func restart() async {
        guard canRestart, let typeChart = stage.typeChart else { return }
        activateEngine(state: initialState, chart: typeChart)
        aiDriver.reset()
        await stage.restart(from: initialState)
    }
}

// MARK: - Private functions
private extension BattleViewModel {
    /// One turn with the player's `action`.
    func play(_ action: BattleAction<Move>) async {
        guard canAct, var engine, let typeChart = stage.typeChart, let snapshot = stage.state else { return }
        stage.beginTurn()
        stage.isResolvingTurn = true
        defer { stage.isResolvingTurn = false }

        // "..." while the AI thinks; cleared once the round plays.
        stage.showTransient(.placeholder)
        let aiAction = await aiDriver.nextOpponentAction(
            in: snapshot,
            opponentMoves: opponentMoves,
            playerMoves: playerMoves,
            typeChart: typeChart
        )
        // Only when the opponent has no moves and Struggle isn't loaded.
        guard let aiAction else {
            stage.clearTransientLines()
            stage.errorMessage = Localized("battle.error.dataNotLoaded")
            return
        }

        // `BattleEngine` is a struct: mutate a copy, then store it back.
        let events = engine.resolveRound(player: action, opponent: aiAction)
        self.engine = engine
        await stage.play(events, syncingTo: engine.state)

        if case .move(let move) = action {
            aiDriver.recordPlayerUsed(move.name, in: events)
        }
        if events.contains(where: Self.isOpponentCaught) {
            opponentCaught = true
            trainer.markCaught(opponentID)
        }
    }

    static func isOpponentCaught(_ event: Event) -> Bool {
        if case .caught(.opponent) = event { return true }
        return false
    }

    func activateEngine(state: BattleState, chart: TypeChart) {
        engine = BattleEngine(state: state, typeChart: chart)
    }
}
