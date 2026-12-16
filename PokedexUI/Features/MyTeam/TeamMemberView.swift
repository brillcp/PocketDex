import SwiftUI
import PokeBattleKit

/// One of the player's Pokémon, opened from My team: its row, then every
/// move it has learned, where the four it carries into battle are picked.
/// "Heal" heals it at the Healing Center, with the price when it has
/// fainted; "Use item" opens "My bag" to heal, cure, revive it or restore
/// PP. Both are
/// always there, dimmed while they wouldn't do anything. The
/// toolbar opens its species' Pokédex page.
struct TeamMemberView: View {
    @State private var speciesPage: Pokemon?
    @State private var showsBag = false
    @State private var usedItemTick = 0
    /// Bumped once the bag closes after an item was used, to flash the
    /// sprite where it can be seen.
    @State private var itemFlashTick = 0
    @State private var hasUsedItem = false
    /// "-1000" rising over Heal when reviving it costs money.
    @State private var feePopups = FloatingPopupStack()

    @State var viewModel: TeamMemberViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                TeamMemberRow(member: viewModel.member, itemFlashTick: itemFlashTick)
                HStack(spacing: DesignKit.Spacing.Primitive.s12) {
                    SecondaryCapsuleButton(icon: DesignKit.Icon.heal, title: healTitle, color: .white, isEnabled: canHeal, fillsWidth: true, action: heal)
                        .opacity(canHeal ? 1 : Opacity.disabled)
                        .overlay(alignment: .top) {
                            FloatingValuePopups(popups: feePopups.popups)
                        }
                    SecondaryCapsuleButton(icon: MyBag.icon, title: "teamMember.useItem", color: .white, isEnabled: viewModel.hasUsableItems, fillsWidth: true, action: showBag)
                        .opacity(viewModel.hasUsableItems ? 1 : Opacity.disabled)
                }
                .padding(.horizontal, DesignKit.Spacing.Primitive.s16)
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
        .animation(DesignKit.Animation.Primitive.snappy20, value: viewModel.needsHealing)
        .sheet(isPresented: $showsBag, onDismiss: flashIfItemUsed) {
            BagSheet(pokemon: viewModel.member.combatant, isUsable: viewModel.canUse, onUse: use)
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
        Button("teamMember.pokedexEntry", systemImage: DesignKit.Icon.dexEntry, action: showSpecies)
            .labelStyle(.iconOnly)
    }

    func showSpecies() {
        speciesPage = viewModel.member.species
    }

    /// While it needs healing and the money covers it.
    var canHeal: Bool {
        viewModel.needsHealing && viewModel.canHeal
    }

    /// "Heal", or "Heal ($1,000)" once it has fainted.
    var healTitle: LocalizedStringKey {
        let cost = viewModel.healingCost
        return cost > 0 ? "teamMember.heal.cost \(cost.pixelFormatted)" : "teamMember.heal"
    }

    /// Heals it; the row shows the result, and a fee floats up in red.
    func heal() {
        let fee = viewModel.healingCost
        withAnimation(DesignKit.Animation.Primitive.easeInOut25) {
            viewModel.heal()
        }
        if fee > 0 {
            feePopups.show("-\(fee.pixelFormatted)", color: Color.pokedexRed)
        }
        usedItemTick += 1
    }

    func showBag() {
        showsBag = true
    }

    /// Uses `item` on it (on `moveName`, for an Ether) and closes the bag;
    /// the row shows the result.
    func use(_ item: BattleItem, on moveName: String?) {
        withAnimation(DesignKit.Animation.Primitive.easeInOut25) {
            viewModel.use(item, on: moveName)
        }
        usedItemTick += 1
        hasUsedItem = true
        showsBag = false
    }

    /// Flashes the sprite white twice, as in battle, once the bag has gone.
    func flashIfItemUsed() {
        guard hasUsedItem else { return }
        hasUsedItem = false
        itemFlashTick += 1
    }
}
