import SwiftUI
import SwiftData

/// The My team tab: every Pokémon the player owns, their starter and all
/// their catches, strongest first. Opening one shows its moves, where its
/// carried four are picked; long-pressing or swiping one offers to
/// release it, and the list animates as it goes. Each is healed from its
/// own page. The toolbar opens Favorites and My bag.
struct MyTeamView: View {
    @Environment(\.colorScheme) private var colorScheme

    /// Highest level first, then in the order caught.
    @Query(sort: [SortDescriptor(\OwnedPokemon.level, order: .reverse), SortDescriptor(\OwnedPokemon.caughtAt)])
    private var owned: [OwnedPokemon]

    @State private var showsBag = false
    @State private var showsFavorites = false

    @State var viewModel: MyTeamViewModel

    var body: some View {
        NavigationStack {
            list
                .foregroundStyle(.white)
                .applyPokedexStyling(title: Tabs.myTeam.title, navColor: colorScheme == .light ? .pokedexRed : .darkGrey)
                .toolbar {
                    ToolbarItem { favorites }
                    ToolbarItem { myBag }
                }
                .onChange(of: owned.map(\.snapshot), initial: true, updateTeam)
                .navigationDestination(item: $viewModel.selected) { member in
                    TeamMemberView(viewModel: viewModel.memberViewModel(for: member))
                }
                .confirmationDialog(
                    releaseTitle,
                    isPresented: isConfirmingRelease,
                    titleVisibility: .visible,
                    presenting: viewModel.releasing
                ) { member in
                    Button("myTeam.release", role: .destructive) {
                        viewModel.release(member)
                    }
                } message: { _ in
                    Text("myTeam.release.message")
                }
                .sheet(isPresented: $showsBag) {
                    NavigationStack {
                        MyBagView()
                    }
                    .presentationDetents([.large])
                }
                .sheet(isPresented: $showsFavorites) {
                    NavigationStack {
                        FavoritesView()
                    }
                }
        }
    }
}

// MARK: - Private
private extension MyTeamView {
    /// A plain list rather than a stack, for the swipe to release.
    var list: some View {
        List(viewModel.team, rowContent: row)
            .listStyle(.plain)
            .listRowSpacing(GridLayout.two.spacing)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .sensoryFeedback(.impact(weight: .light), trigger: viewModel.selected)
    }

    /// Opens the member; long-press or swipe to release it.
    func row(for member: TeamMember) -> some View {
        Button {
            viewModel.selected = member
        } label: {
            HStack(spacing: DesignKit.Spacing.Primitive.s0) {
                TeamMemberRow(member: member)
                Spacer()
                Text(">").foregroundStyle(.secondary)
            }
            .font(.pixel14)
            .padding(.trailing)
            .background(Color.cardBackground)
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .contextMenu {
            if viewModel.canRelease {
                releaseButton(for: member, role: .destructive)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if viewModel.canRelease {
                releaseButton(for: member)
                    .tint(Color.pokedexRed)
            }
        }
    }

    /// New rows from the query. Animated once the list is showing, so a
    /// release slides its row out; not the first fill, which would grow
    /// the rows in from narrow.
    func updateTeam() {
        guard !viewModel.team.isEmpty else {
            viewModel.update(owned: owned)
            return
        }
        withAnimation(DesignKit.Animation.Primitive.easeInOut25) {
            viewModel.update(owned: owned)
        }
    }

    /// Asks to confirm first, so a full swipe doesn't release at once.
    func releaseButton(for member: TeamMember, role: ButtonRole? = nil) -> some View {
        Button("myTeam.release", systemImage: DesignKit.Icon.release, role: role) {
            viewModel.askToRelease(member)
        }
    }

    var releaseTitle: Text {
        Text("myTeam.release.title \(viewModel.releasing?.species.name.capitalized ?? "")")
    }

    /// Shown while a release waits for the player's answer.
    var isConfirmingRelease: Binding<Bool> {
        Binding(
            get: { viewModel.releasing != nil },
            set: { if !$0 { viewModel.releasing = nil } }
        )
    }

    var favorites: some View {
        Button(Favorites.title, systemImage: Favorites.icon, action: showFavorites)
            .labelStyle(.iconOnly)
    }

    var myBag: some View {
        Button(MyBag.title, systemImage: MyBag.icon, action: showBag)
            .labelStyle(.iconOnly)
    }

    func showBag() {
        showsBag = true
    }

    func showFavorites() {
        showsFavorites = true
    }
}
