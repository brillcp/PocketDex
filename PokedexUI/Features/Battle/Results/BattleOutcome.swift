import Foundation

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
