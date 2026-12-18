import PokeBattleKit
import SwiftUI

/// The moves learned, one cell per row with its type, power and accuracy,
/// each rising in as it's revealed.
struct NewMovesSection: View {
    let moves: [Move]

    var body: some View {
        ResultsSection(title: "results.newMoves") {
            VStack(spacing: GridLayout.two.spacing) {
                ForEach(moves, id: \.name) { move in
                    MoveCell(move: move, mode: .loadout(selected: false))
                        .equatable()
                        .transition(DesignKit.Animation.Transition.riseIn)
                }
            }
        }
    }
}
