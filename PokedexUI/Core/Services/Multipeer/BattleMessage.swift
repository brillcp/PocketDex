import Foundation
import PokeBattleKit

/// Wire protocol version for PokeBattleKit's `BattleMessage<PokemonSummary>`.
/// Bumped on any breaking change to the messages: PokeBattleKit's message
/// and `Event` formats and battle rules, or `PokemonSummary`. Exchanged in `.hello`; peers reject mismatches (see
/// `MultiplayerSetupViewModel`), so devices running different app versions
/// fail cleanly instead of misreading messages.
enum MultipeerProtocol {
    /// 2: level-50 stats, new events (flinched, failed, hitCount) and new
    /// move fields. 3: freeze (frozenSolid, thawed), situational move power,
    /// smaller loadouts, and Pokémon weight in `PokemonSummary`. 4: bag
    /// items (the bag in challenges, `itemCommitted`, and the usedItem and
    /// statusCured events). 5: Poké Balls (ballShook, caught, brokeFree
    /// events) and the per-battle item limit. 6: rematches (both devices
    /// answer `.rematch`). 7: Normal Rules: each player's own Pokémon, with
    /// its own level in `PokemonSummary` for experience. 8: PP, accuracy
    /// and evasion, Dire Hit and Mist (ppSpent, ppRestored, statAtLimit,
    /// gettingPumped and the mist events), and the move an Ether is used
    /// on in `itemCommitted`.
    static let version: Int = 8
}
