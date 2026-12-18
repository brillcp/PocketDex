import SwiftUI

/// The item a beaten wild Pokémon dropped into "My bag".
struct NewItemSection: View {
    let itemName: String

    var body: some View {
        ResultsSection(title: "results.newItem") {
            ResultsRow(title: itemName.pretty) {
                ItemImage(itemName: itemName)
            }
        }
    }
}
