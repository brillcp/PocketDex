import SwiftUI
import PokeBattleKit

/// One of the player's Pokémon, opened from My team: its row, then every
/// move it has learned, where the four it carries into battle are picked.
/// "Use item" opens "My bag" to heal, cure or revive it. The toolbar opens
/// its species' Pokédex page.
struct TeamMemberView: View {
    @State private var speciesPage: Pokemon?
    @State private var showsBag = false
    @State private var usedItemTick = 0

    @State var viewModel: TeamMemberViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                TeamMemberRow(member: viewModel.member)
                if viewModel.hasUsableItems {
                    SecondaryCapsuleButton(icon: MyBag.icon, title: "teamMember.useItem", color: .white, action: showBag)
                        .transition(.blurReplace)
                }
                MovePickerGrid(moveSelection: viewModel.selection, recommendationTitle: "loadout.carried")
            }
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(.white)
        .applyPokedexStyling(title: "\(viewModel.member.combatant.name)", navColor: .darkGrey)
        .toolbar {
            ToolbarItem { pokedexEntry }
        }
        .animation(DesignKit.Animation.Primitive.snappy20, value: viewModel.hasUsableItems)
        .sheet(isPresented: $showsBag) {
            BagSheet(isUsable: viewModel.canUse, onUse: use)
        }
        .sensoryFeedback(.success, trigger: usedItemTick)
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

    func showBag() {
        showsBag = true
    }

    /// Uses `item` on it and closes the bag; the row shows the result.
    func use(_ item: BattleItem) {
        withAnimation(DesignKit.Animation.Primitive.easeInOut25) {
            viewModel.use(item)
        }
        usedItemTick += 1
        showsBag = false
    }
}
