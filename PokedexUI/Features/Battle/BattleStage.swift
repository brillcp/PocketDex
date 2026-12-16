import SwiftUI
import PokeBattleKit

/// The part of the battle screen that's the same whatever decides the
/// opponent's turn: the displayed state, the log, the winner, the animator,
/// and playing a round's events back. `BattleViewModel` (the AI) and
/// `MultiplayerBattleViewModel` (another device) each own one and only add
/// how a turn gets resolved.
///
/// `state` is a copy that follows the events as they animate
/// (`BattleState.apply`); `play(_:syncingTo:)` then snaps it to the
/// authoritative state where there is one.
@MainActor
@Observable
final class BattleStage {
    /// What the stage shows of a combatant beyond its battle state.
    struct Fighter {
        let id: Int
        let name: String
        let frontSprite: String
        let cry: String?
    }

    /// The opening line.
    enum Entrance {
        /// "A wild X appeared!", against the AI.
        case wild
        /// "X is ready to battle!", against another device.
        case peer
    }

    private let eventPlayer: BattleEventPlayer
    private let spriteColors: SpriteColorResolver
    private let player: Fighter
    private let opponent: Fighter
    private let entrance: Entrance

    let animator: BattleAnimator
    let formatter: BattleLogFormatter
    /// The player's moves, in the order shown.
    let moves: [Move]
    /// Shown in place of the moves once they're all out of PP; `nil` if
    /// the catalogue hadn't loaded it.
    let struggle: Move?
    /// For effectiveness labels; `nil` if the catalogue hadn't loaded.
    let typeChart: TypeChart?

    var state: BattleState?
    var log: [BattleLogEntry] = []
    var isResolvingTurn = false
    var winner: Side?
    var errorMessage: String?
    /// The level the player's Pokémon has grown to after the battle, for
    /// its HP card; `nil` while it's still the level it fought at.
    var playerLevel: Int?

    init(
        player: Fighter,
        opponent: Fighter,
        moves: [Move],
        state: BattleState,
        entrance: Entrance,
        services: BattleServices
    ) {
        let animator = BattleAnimator(timing: services.timing)
        let formatter = BattleLogFormatter(playerName: player.name, opponentName: opponent.name)
        self.player = player
        self.opponent = opponent
        self.entrance = entrance
        self.moves = moves
        self.struggle = services.catalog.move(named: "struggle")
        self.typeChart = services.catalog.typeChart
        self.state = state
        self.animator = animator
        self.formatter = formatter
        self.eventPlayer = BattleEventPlayer(
            formatter: formatter,
            animator: animator,
            audioPlayer: services.audioPlayer,
            playerCry: player.cry,
            opponentCry: opponent.cry
        )
        self.spriteColors = SpriteColorResolver(
            spriteLoader: services.spriteLoader,
            imageColorAnalyzer: services.imageColorAnalyzer
        )
    }
}

// MARK: - Public functions
extension BattleStage {
    var playerName: String { player.name }
    var opponentName: String { opponent.name }

    /// Items the player may still use this battle; `nil` with no limit.
    var itemUsesLeft: Int? { state?.itemUsesLeft(for: .player) }

    /// Type effectiveness of `move` against the current opponent.
    func effectiveness(for move: Move) -> Double? {
        guard let types = state?.opponent.typeNames, !types.isEmpty else { return nil }
        return typeChart?.multiplier(attacking: move.typeName, defenders: types)
    }

    /// The entrance and both sprites' colors, together.
    func prepare() async {
        let player = player
        let opponent = opponent
        async let entrance: Void = playEntrance()
        async let colors: Void = spriteColors.resolve(
            playerID: player.id,
            playerSpriteURL: player.frontSprite,
            opponentID: opponent.id,
            opponentSpriteURL: opponent.frontSprite,
            animator: animator
        )
        _ = await (entrance, colors)
    }

    /// The player has chosen; fires the turn's haptic.
    func beginTurn() {
        animator.attackTick += 1
    }

    /// A line shown only until the round plays ("...", "Waiting for
    /// opponent", "Pick a move").
    func showTransient(_ entry: BattleLogEntry) {
        log.append(entry)
    }

    func clearTransientLines() {
        withAnimation(DesignKit.Animation.Primitive.easeOut25) {
            log.removeAll { $0.kind != .regular }
        }
    }

    /// Plays a round's events in order, then syncs to `authoritative` (an
    /// engine's state) where there is one, since events don't carry every
    /// counter (sleep turns, recharge).
    func play(_ events: [Event], syncingTo authoritative: BattleState?) async {
        clearTransientLines()
        await eventPlayer.play(events, into: self)
        if let authoritative {
            state = authoritative
        }
    }

    /// What the player got: its HP card at the new level (unless
    /// `updatesCardLevel` is off, as between devices, where the card shows
    /// the battle's level), any item the wild Pokémon dropped flying over
    /// to the player's, then a moment before the results screen, which
    /// shows the experience, levels, money, the drop and new moves.
    func playReward(_ reward: BattleReward, updatesCardLevel: Bool = true) async {
        if reward.levelledUp, updatesCardLevel {
            playerLevel = reward.after.level
        }
        if let drop = reward.drop {
            await animator.playDrop(drop)
        }
        try? await Task.sleep(for: animator.timing.betweenEvents)
    }

    /// Back to `initialState` for a rematch, with the entrance again.
    func restart(from initialState: BattleState) async {
        animator.reset()
        state = initialState
        log = []
        winner = nil
        await playEntrance()
    }
}

// MARK: - Private functions
private extension BattleStage {
    /// A log line, with time to read it.
    func showLine(_ line: AttributedString) async {
        log.append(.regular(line))
        try? await Task.sleep(for: animator.timing.betweenEvents)
    }

    func playEntrance() async {
        let line: (Color?) -> AttributedString = switch entrance {
        case .wild: formatter.wildAppeared
        case .peer: formatter.opponentReady
        }
        await eventPlayer.playEntrance(into: self, announcement: line)
    }
}

extension BattleStage: BattleEventSink {}
