import SwiftUI
import PokeBattleKit

/// `BattleViewModelProtocol` implementation that runs a turn-based battle
/// across two devices over `MultipeerService`.
///
/// The turn protocol is PokeBattleKit's `PeerBattle`: the host runs the
/// engine and both devices play its resolved rounds (the guest's mirrored,
/// so its own pokemon is always `.player`), with turn numbers to ignore
/// stale messages. This view model feeds it actions and the peer's `.turn`
/// messages, and carries out the steps it returns: send, prompt, play. What's
/// shown lives in its `BattleStage`.
///
/// A rematch (`BattleRematching`) starts once both players have asked: each
/// device sends `.rematch`, and whichever hears the other's after asking
/// itself starts over from the opening state with a fresh `PeerBattle`.
///
/// Items are used up, as in a wild battle: each one the player uses leaves
/// their saved "My bag", and a rematch starts with what both bags have
/// left. Both devices play the same events, so they agree on both bags.
///
/// The after-battle is `BattleConclusion`'s: a win gives the player's
/// Pokémon experience and prize money, a draw experience, worked out for
/// the other Pokémon at its own level, though both battled at 50. Each
/// device awards its own player, so a draw gives both. Continue
/// (`BattleConcluding`) then opens the results.
@MainActor
@Observable
final class MultiplayerBattleViewModel {
    private let multipeer: any PeerMessaging
    private let role: PeerBattle.Role
    private let peerMoves: [Move]
    /// The opening state, kept so a rematch can start over from it, with
    /// the items used so far taken out of both bags.
    private var initialState: BattleState
    /// The player's saved "My bag", which items they use leave; `nil`
    /// leaves it alone.
    private let bag: (any BagStoring)?
    /// `nil` if the catalogue hadn't loaded, so the battle can't start.
    private var battle: PeerBattle?
    private var listenTask: Task<Void, Never>?
    /// This player has asked for a rematch.
    private var wantsRematch = false
    /// The other player has asked for a rematch.
    private var peerWantsRematch = false
    private let conclusion: BattleConclusion

    let stage: BattleStage

    init(
        role: PeerBattle.Role,
        selfSummary: PokemonSummary,
        selfMoves: [Move],
        peerSummary: PokemonSummary,
        peerMoves: [Move],
        selfBag: BattleBag,
        peerBag: BattleBag,
        multipeer: any PeerMessaging,
        services: BattleServices,
        bag: (any BagStoring)? = nil,
        prize: BattlePrize? = nil
    ) {
        let selfCombatant = Combatant(
            pokemon: selfSummary,
            moves: selfMoves.map { MoveSnapshot(from: $0) },
            rules: services.rules
        )
        let peerCombatant = Combatant(
            pokemon: peerSummary,
            moves: peerMoves.map { MoveSnapshot(from: $0) },
            rules: services.rules
        )
        let initialState = BattleState(
            player: selfCombatant,
            opponent: peerCombatant,
            playerBag: selfBag,
            opponentBag: peerBag,
            rules: services.rules
        )
        let stage = BattleStage(
            player: .init(id: selfSummary.id, name: selfSummary.name, frontSprite: selfSummary.frontSprite, cry: selfSummary.cryURL),
            opponent: .init(id: peerSummary.id, name: peerSummary.name, frontSprite: peerSummary.frontSprite, cry: peerSummary.cryURL),
            moves: selfMoves,
            state: initialState,
            entrance: .peer,
            services: services
        )
        self.multipeer = multipeer
        self.bag = bag
        self.conclusion = BattleConclusion(prize: prize, updatesCardLevel: false)
        self.role = role
        self.peerMoves = peerMoves
        self.initialState = initialState
        self.stage = stage
        // Both peers use the chart for effectiveness labels; only the host's
        // `PeerBattle` runs the engine.
        if let chart = services.catalog.typeChart {
            self.battle = PeerBattle(role: role, state: initialState, typeChart: chart, peerMoves: peerMoves)
        } else {
            stage.errorMessage = Localized("battle.error.dataNotLoaded")
        }
    }

    /// Ends the listen loop with the screen, rather than at the next event
    /// after deinit.
    isolated deinit {
        listenTask?.cancel()
    }
}

// MARK: - Public functions
extension MultiplayerBattleViewModel: BattleViewModelProtocol {
    var canAct: Bool {
        guard let battle else { return false }
        return battle.committedAction == nil && stage.errorMessage == nil && stage.winner == nil && !stage.isResolvingTurn
    }

    func prepare() async {
        startListening()
        await stage.prepare()
    }

    func perform(_ action: BattleAction<Move>) async {
        guard canAct else { return }
        if case .item = action, !canUseItem { return }
        await commit(action)
    }
}

extension MultiplayerBattleViewModel: BattleConcluding {
    var canContinue: Bool {
        conclusion.isDone && !stage.isResolvingTurn
    }

    var reward: BattleReward? { conclusion.reward }
}

extension MultiplayerBattleViewModel: BattleRematching {
    /// Once the battle is over, until this player has asked.
    var canRestart: Bool {
        stage.winner != nil && !stage.isResolvingTurn && battle != nil && !wantsRematch && conclusion.isDone
    }

    /// Asks the other player, or accepts if they've already asked.
    func restart() async {
        guard canRestart else { return }
        wantsRematch = true
        multipeer.send(.rematch)
        if peerWantsRematch {
            await startRematch()
        } else {
            stage.showTransient(.prompt(stage.formatter.waitingForOpponent()))
        }
    }
}

// MARK: - Private functions
private extension MultiplayerBattleViewModel {
    /// Commits this device's action for the turn and waits for the peer.
    func commit(_ action: BattleAction<Move>) async {
        guard let steps = battle?.commit(action) else { return }
        stage.beginTurn()
        stage.showTransient(.prompt(stage.formatter.waitingForOpponent()))
        await perform(steps)
    }

    /// Consumes the multipeer event stream for the lifetime of the screen.
    /// `[weak self]` lets the view model deinit when the battle is popped,
    /// and `deinit` cancels the task.
    func startListening() {
        guard listenTask == nil else { return }

        let stream = multipeer.events()
        listenTask = Task { [weak self] in
            for await event in stream {
                guard let self else { return }
                if case .message(let message) = event {
                    await self.handle(message)
                }
            }
        }
    }

    func handle(_ message: BattleMessage<PokemonSummary>) async {
        switch message {
        case .turn(let turn):
            guard let steps = battle?.receive(turn) else { return }
            await perform(steps)
        case .disconnect:
            // Leaving after the battle is decided is normal; keep the result.
            guard stage.winner == nil else { return }
            stage.errorMessage = Localized("multiplayer.error.disconnected")
        case .rematch:
            peerWantsRematch = true
            if wantsRematch {
                await startRematch()
            } else {
                stage.showTransient(.prompt(stage.formatter.rematchRequested()))
            }
        case .hello, .challengeProposed, .challengeAccepted, .challengeDeclined:
            break
        }
    }

    /// Carries out `PeerBattle`'s steps in order. Its messages come before
    /// the round's events, so both devices play the round together.
    func perform(_ steps: [PeerBattle.Step]) async {
        for step in steps {
            switch step {
            case .send(let turn):
                multipeer.send(.turn(turn))
            case .peerCommitted:
                stage.showTransient(.prompt(stage.formatter.chooseMove()))
            case .play(let events):
                useItems(in: events)
                await playRound(events)
                // The host gets no `.ended` step: its round's events end it.
                if let winner = BattleConclusion.ending(of: events) {
                    await conclude(winner: winner)
                }
            case .ended(let winner):
                await conclude(winner: winner)
            }
        }
    }

    /// The battle is over: shows the winner and awards the player, once
    /// (the guest hears of it twice, from the events and the host).
    func conclude(winner: Side?) async {
        stage.winner = BattleEventPlayer.shownWinner(winner)
        await conclusion.conclude(BattleConclusion.outcome(winner: winner, caught: false), on: stage)
    }

    /// Takes the items used in `events` out of the bags a rematch starts
    /// with, and the player's out of their saved bag.
    func useItems(in events: [Event]) {
        for case .usedItem(let side, let itemName) in events {
            switch side {
            case .player:
                initialState.playerBag.remove(itemName)
                bag?.remove(itemName)
            case .opponent:
                initialState.opponentBag.remove(itemName)
            }
        }
    }

    /// Both players asked: start over from the opening state, with turn
    /// numbers from the start on both devices.
    func startRematch() async {
        wantsRematch = false
        peerWantsRematch = false
        conclusion.reset()
        guard let typeChart = stage.typeChart else { return }
        battle = PeerBattle(role: role, state: initialState, typeChart: typeChart, peerMoves: peerMoves)
        await stage.restart(from: initialState)
    }

    /// The host syncs to its engine's state afterwards; the guest has no
    /// engine, so the played events are its state.
    func playRound(_ events: [Event]) async {
        stage.isResolvingTurn = true
        await stage.play(events, syncingTo: battle?.hostState)
        stage.isResolvingTurn = false
    }
}
