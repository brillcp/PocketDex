import SwiftUI
import PokeBattleKit

extension Status {
    /// The status's color, for its badge, its log lines and the flash on
    /// the sprite it lands on. White for no status.
    var color: Color {
        switch self {
        case .none: .white
        case .paralysis: .yellow
        case .burn: .orange
        case .poison: .purple
        case .sleep: .gray
        case .freeze: .cyan
        }
    }
}
