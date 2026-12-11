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

/// A battle that can be replayed from the start once it's over, with the
/// same Pokémon and moves: between two devices, once both players have
/// asked. Wild battles have none.
@MainActor
protocol BattleRematching: AnyObject {
    var canRestart: Bool { get }
    /// Ask for a rematch: reset to the opening state and replay the
    /// entrance, once the other side agrees where there is one.
    func restart() async
}

/// A wild battle, which has an after-battle for the player: what their
/// Pokémon gained, then on to the results screen.
@MainActor
protocol BattleConcluding: AnyObject {
    /// The battle is over and its after-battle lines have played, so the
    /// player can move on.
    var canContinue: Bool { get }
    /// What the player's Pokémon gained; `nil` after a loss.
    var reward: BattleReward? { get }
}

/// A battle whose bag takes in what the player bought or sold in the
/// Market mid-battle: a wild battle. Not one between two devices, where
/// each player's bag is shared with the other.
@MainActor
protocol BattleRestocking: AnyObject {
    /// Takes this battle's bag from "My bag" again.
    func restockBag()
}

/// `BattleViewModelProtocol` and `BattleConcluding` for battles against a
/// wild Pokémon, played by the AI.
///
/// The player's Pokémon fights at its own level and the wild one at the
/// level it was met at. The after-battle is `BattleConclusion`'s: a win
/// gives experience and prize money, a draw or a catch experience; a catch
/// also adds the wild Pokémon to the player's Pokémon at its level. There's no rematch:
/// the player battles again from the Pokémon's page.
///
/// Each turn: ask `BattleAIDriver` for the opponent's action (an item from
/// its bag or a move), resolve the round synchronously with the value-type
/// `BattleEngine`, then play the events on the stage.
///
/// The player brings "My bag"; the opponent only has a bag on hard
/// (`ItemStrategy.bag(for:)`). Both are the battle's own copies in
/// `BattleState`, and each side may use up to
/// `BattleRules.itemsPerBattle` items. Each item the player uses, a thrown
/// Poké Ball included, also leaves the saved bag.
///
/// As in the games, the player's Pokémon isn't healed afterwards: it
/// starts with the HP and status it kept, and keeps them after each round.
/// A caught Pokémon joins as hurt as it was.
@MainActor
@Observable
final class BattleViewModel {
    private let opponentMoves: [Move]
    private let playerMoves: [Move]
    private let aiDriver: BattleAIDriver
    /// The player's Pokémon, which keeps its HP and status after each
    /// round, as in the games.
    private let fighter: OwnedPokemon
    /// Where a catch of the opponent joins the player's Pokémon.
    private let store: any OwnedPokemonStoring
    /// "My bag", for the bag again after the Market.
    private let bag: any BagStoring
    /// Items the player uses leave the saved "My bag".
    private let spentItems: SpentItems
    /// The wild Pokémon's species and level, for a catch.
    private let opponentSpecies: Pokemon
    private let opponentLevel: Int
    /// The authoritative battle; the stage shows a copy that follows its
    /// events.
    private var engine: BattleEngine?
    private let conclusion: BattleConclusion

    let stage: BattleStage

    /// `fighter` is the player's Pokémon, shown as `player`.
    init(
        fighter: OwnedPokemon,
        player: PokemonViewModel,
        opponent: PokemonViewModel,
        opponentLevel: Int,
        playerMoves: [Move],
        opponentMoves: [Move],
        playerBag: BattleBag,
        wild: WildEncounter?,
        difficulty: Difficulty,
        aiService: any MoveChoosing,
        services: BattleServices,
        store: any OwnedPokemonStoring,
        bag: any BagStoring,
        rewards: BattleRewards
    ) {
        // Same rules for both sides and no HP edge for the player; each
        // fights at its own level, and the player's with the HP and status
        // it kept from its last battle. The difficulty sets how the AI plays
        // and whether it has a bag, not its level.
        let p = fighter.withCondition(Combatant(
            pokemon: player,
            moves: playerMoves.map { MoveSnapshot(from: $0) },
            rules: services.rules,
            level: fighter.level
        ))
        let o = Combatant(
            pokemon: opponent,
            moves: opponentMoves.map { MoveSnapshot(from: $0) },
            rules: services.rules,
            level: opponentLevel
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
        self.playerMoves     = playerMoves
        self.opponentMoves   = opponentMoves
        self.aiDriver        = BattleAIDriver(service: aiService, difficulty: difficulty)
        self.fighter         = fighter
        self.store           = store
        self.bag             = bag
        self.spentItems      = SpentItems(bag: bag)
        self.opponentSpecies = opponent.pokemon
        self.opponentLevel   = opponentLevel
        self.stage           = stage
        self.conclusion      = BattleConclusion(
            prize: BattlePrize(
                fighter: fighter,
                fighterSpecies: player.pokemon,
                opponentSpecies: opponent.pokemon,
                opponentLevel: opponentLevel,
                rewards: rewards,
                dropsItems: true
            ),
            updatesCardLevel: true
        )
        AIDebugLog.log(.bags(initialState))
        // Read without trapping: if the battle catalogue hasn't loaded, the
        // battle can't start and says so instead of crashing.
        if let chart = services.catalog.typeChart {
            engine = BattleEngine(state: initialState, typeChart: chart)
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

extension BattleViewModel: BattleConcluding {
    var canContinue: Bool {
        conclusion.isDone && !stage.isResolvingTurn
    }

    var reward: BattleReward? { conclusion.reward }
}

extension BattleViewModel: BattleRestocking {
    /// Items used leave "My bag" each round, so it holds what this battle's
    /// bag does, plus what the Market added and less what it took.
    func restockBag() {
        guard var state = engine?.state, let typeChart = stage.typeChart else { return }
        state.playerBag = bag.battleBag()
        engine = BattleEngine(state: state, typeChart: typeChart)
        stage.state = state
    }
}

// MARK: - Private functions
private extension BattleViewModel {
    /// One turn with the player's `action`, and the after-battle if it ends
    /// the battle.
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
        let caught = keep(events, in: engine.state)
        if let ending = BattleConclusion.ending(of: events) {
            await conclusion.conclude(BattleConclusion.outcome(winner: ending, caught: caught), on: stage)
        }
    }

    /// Saves what the round changed for the player: the items they used
    /// leave "My bag", their Pokémon keeps its HP and status, and a caught
    /// opponent joins their Pokémon as hurt as it was. Returns whether it
    /// was caught.
    func keep(_ events: [Event], in state: BattleState) -> Bool {
        spentItems.remove(usedIn: events)
        store.keepCondition(of: fighter, from: state.player)
        guard events.contains(where: Self.isOpponentCaught) else { return false }
        let caughtPokemon = store.addPokemon(opponentSpecies, level: opponentLevel)
        store.keepCondition(of: caughtPokemon, from: state.opponent)
        return true
    }

    static func isOpponentCaught(_ event: Event) -> Bool {
        if case .caught(.opponent) = event { return true }
        return false
    }
}
