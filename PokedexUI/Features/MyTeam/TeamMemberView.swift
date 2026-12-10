import SwiftUI

/// One of the player's Pokémon, opened from My team: its row, then every
/// move it has learned, where the four it carries into battle are picked.
/// The toolbar opens its species' Pokédex page.
struct TeamMemberView: View {
    @State private var speciesPage: Pokemon?

    @State var viewModel: TeamMemberViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                TeamMemberRow(member: viewModel.member)
                MovePickerGrid(moveSelection: viewModel.selection, recommendationTitle: "loadout.carried")
            }
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(.white)
        .applyPokedexStyling(title: "\(viewModel.member.combatant.name)", navColor: .darkGrey)
        .toolbar {
            ToolbarItem { pokedexEntry }
        }
        .task(viewModel.prepare)
        .onChange(of: viewModel.selection.selectionOrder, viewModel.carrySelection)
        .pokemonDetailDestination(item: $speciesPage)
    }
}

// MARK: - Private
private extension TeamMemberView {
    var pokedexEntry: some View {
        Button("teamMember.pokedexEntry", systemImage: "book.closed.fill", action: showSpecies)
            .labelStyle(.iconOnly)
    }

    func showSpecies() {
        speciesPage = viewModel.member.species
    }
}
