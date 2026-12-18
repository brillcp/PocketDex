import SwiftUI

/// The wild Pokémon caught: its sprite, name and level.
struct CaughtSection: View {
    let caught: CaughtPokemon

    var body: some View {
        ResultsSection(title: "results.caught") {
            ResultsRow(title: caught.species.name.capitalized, detail: "battle.level \(caught.level)") {
                SpriteImage(url: caught.species.frontSprite, style: .plain)
            }
        }
    }
}
