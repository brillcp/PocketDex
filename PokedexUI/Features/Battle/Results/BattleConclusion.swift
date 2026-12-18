import Foundation
import Observation
import PokeBattleKit

/// How a battle ended for the player.
enum BattleOutcome: Equatable {
    /// The opponent fainted.
    case won
    /// The opponent was caught.
    case caught
    /// Both fainted together.
    case draw
    case lost
}

/// The after-battle both battle view models share: what the player gets
/// for the outcome, played on the stage, and whether it's done so the
/// player can continue.
///
/// A win gives experience and prize money; a catch or a draw gives
/// experience; a loss gives nothing.
@MainActor
@Observable
final class BattleConclusion {
    /// What the battle can give; `nil` gives nothing.
    private let prize: BattlePrize?
    /// Whether a level-up shows on the player's HP card. Off between
    /// devices, where the card shows the battle's level.
    private let updatesCardLevel: Bool

    /// What the player got; `nil` until awarded, and after a loss.
    private(set) var reward: BattleReward?
    /// The after-battle has played (or there was none).
    private(set) var isDone = false
    /// Concluding has begun, so a second report of the same ending (the
    /// played `.ended` event, then the host's confirmation) awards nothing
    /// more.
    private var hasConcluded = false

    init(prize: BattlePrize?, updatesCardLevel: Bool) {
        self.prize = prize
        self.updatesCardLevel = updatesCardLevel
    }
}

// MARK: - Public functions
extension BattleConclusion {
    /// Awards the player for `outcome` and plays it on `stage`.
    /// Only the first call for a battle counts.
    func conclude(_ outcome: BattleOutcome, on stage: BattleStage) async {
        guard !hasConcluded else { return }
        hasConcluded = true
        if outcome != .lost, let prize {
            let reward = await prize.award(paysMoney: outcome == .won, caught: outcome == .caught)
            self.reward = reward
            await stage.playReward(reward, updatesCardLevel: updatesCardLevel)
        }
        isDone = true
    }

    /// Ready for a rematch.
    func reset() {
        reward = nil
        isDone = false
        hasConcluded = false
    }

    /// The outcome for the player from a battle's ending events: `winner`
    /// is the `.ended` event's (`nil` for a draw), and a catch shows as a
    /// `.caught` event.
    /// The winner the `.ended` event among `events` names: `.some(nil)` for
    /// a draw, or `nil` when the battle goes on.
    static func ending(of events: [Event]) -> Side?? {
        for case .ended(let winner) in events {
            return .some(winner)
        }
        return nil
    }

    static func outcome(winner: Side?, caught: Bool) -> BattleOutcome {
        switch winner {
        case .player: caught ? .caught : .won
        case .opponent: .lost
        case nil: .draw
        }
    }
}
