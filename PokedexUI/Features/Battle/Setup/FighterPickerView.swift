import SwiftUI
import SwiftData

/// Sheet for choosing which of your Pokémon to send out against a wild one.
///
/// "Battle" on a Pokémon's page means "I want to battle this one", so the
/// opponent is fixed and the player picks one of their own Pokémon. Each
/// is a row with as much as it would bring to the battle: HP, level and
/// experience, types, stats and carried moves. Choosing one pushes the
/// loadout screen.
struct FighterPickerView: View {
    let onStart: (BattleLaunch) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: FighterPickerViewModel
    /// Highest level first, then in the order caught.
    @Query(sort: [SortDescriptor(\OwnedPokemon.level, order: .reverse), SortDescriptor(\OwnedPokemon.caughtAt)])
    private var owned: [OwnedPokemon]

    init(viewModel: FighterPickerViewModel, onStart: @escaping (BattleLaunch) -> Void) {
        self.viewModel = viewModel
        self.onStart = onStart
    }

    var body: some View {
        NavigationStack {
            list
                .foregroundStyle(.white)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(role: .cancel, action: dismiss.callAsFunction)
                    }
                }
                .applyPokedexStyling(title: "fighterPicker.title", navColor: .darkGrey)
                .onChange(of: TeamMembers.Changes(owned), initial: true) {
                    viewModel.update(owned: owned)
                }
                .sensoryFeedback(.impact(weight: .light), trigger: viewModel.chosen)
                .navigationDestination(item: $viewModel.chosen) { fighter in
                    BattleLoadoutView(viewModel: viewModel.setupViewModel(for: fighter)) { launch in
                        dismiss()
                        onStart(launch)
                    }
                }
        }
    }
}

// MARK: - Private
private extension FighterPickerView {
    /// One row per Pokémon, with what it would bring to the battle. A
    /// fainted one can't be sent out.
    var list: some View {
        ScrollView {
            LazyVStack(spacing: GridLayout.two.spacing) {
                ForEach(viewModel.fighters) { fighter in
                    Button {
                        viewModel.chosen = fighter
                    } label: {
                        TeamMemberRow(member: fighter)
                    }
                    .buttonStyle(.plain)
                    .disabled(fighter.isFainted)
                    .opacity(fighter.isFainted ? Opacity.disabled : 1)
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}
