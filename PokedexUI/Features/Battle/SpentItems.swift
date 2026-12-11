import Foundation
import PokeBattleKit

/// Items used up in battle: each one the player uses, a thrown Poké Ball
/// included, leaves their saved "My bag". Both battle view models use it,
/// wild and Versus.
@MainActor
struct SpentItems {
    let bag: any BagStoring

    /// Takes each item the player used in `events` out of the bag.
    func remove(usedIn events: [Event]) {
        for case .usedItem(.player, let itemName) in events {
            bag.remove(itemName)
        }
    }
}
