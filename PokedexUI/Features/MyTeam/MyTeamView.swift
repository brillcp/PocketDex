import SwiftUI
import SwiftData

/// The My team tab: every Pokémon the player owns, their starter and all
/// their catches, strongest first. Opening one shows its moves, where its
/// carried four are picked. The toolbar opens Favorites and My bag.
struct MyTeamView: View {
    /// Highest level first, then in the order caught.
    @Query(sort: [SortDescriptor(\OwnedPokemon.level, order: .reverse), SortDescriptor(\OwnedPokemon.caughtAt)])
    private var owned: [OwnedPokemon]
    @State private var showsBag = false

    @State var viewModel: MyTeamViewModel

    var body: some View {
        NavigationStack {
            list
                .foregroundStyle(.white)
                .applyPokedexStyling(title: Tabs.myTeam.title)
                .toolbar {
                    ToolbarItem { favorites }
                    ToolbarItem { myBag }
                }
                .onChange(of: TeamMembers.Changes(owned), initial: true) {
                    viewModel.update(owned: owned)
                }
                .navigationDestination(item: $viewModel.selected) { member in
                    TeamMemberView(viewModel: viewModel.memberViewModel(for: member))
                }
                .sheet(isPresented: $showsBag) {
                    NavigationStack {
                        MyBagView()
                    }
                    .presentationDetents([.large])
                }
        }
    }
}

// MARK: - Private
private extension MyTeamView {
    var list: some View {
        ScrollView {
            LazyVStack(spacing: GridLayout.two.spacing) {
                ForEach(viewModel.team) { member in
                    Button {
                        viewModel.selected = member
                    } label: {
                        TeamMemberRow(member: member)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.impact(weight: .light), trigger: viewModel.selected)
    }

    var favorites: some View {
        NavigationLink {
            FavoritesView()
        } label: {
            Label(Favorites.title, systemImage: Favorites.icon)
        }
        .labelStyle(.iconOnly)
    }

    var myBag: some View {
        Button(MyBag.title, systemImage: MyBag.icon, action: showBag)
            .labelStyle(.iconOnly)
    }

    func showBag() {
        showsBag = true
    }
}
